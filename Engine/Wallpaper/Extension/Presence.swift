import CoreGraphics
import Foundation

/// Whether the Mac is really locked or showing the screen saver.
///
/// WallpaperAgent tells each surface what it is for, but that is not proof. System Settings'
/// screen saver preview uses a full-size surface marked `idle`, just like the real screen
/// saver, and going by that made the desktop animate. So only macOS itself counts here: the
/// session lock state, and the lock and screen saver announcements. Used on `Stage.queue`.
final class Presence {
    private let readLock: () -> Bool?
    init(readLock: @escaping () -> Bool? = {
        guard let info = CGSessionCopyCurrentDictionary() as? [String: Any] else { return nil }
        return info["CGSSessionScreenIsLocked"] as? Bool ?? false
    }) {
        self.readLock = readLock
    }

    /// Used by the surface lifecycle tests.
    var override: Bool?
    private(set) var saver = false          // the screen saver is on
    private var lockedHint = false          // relied on only where the session state is hidden
    private var session: Bool?              // the window server's answer; nil where unavailable
    private var checked = -Double.infinity
    private var observers: [NSObjectProtocol] = []

    var locked: Bool { sessionLocked() ?? lockedHint }
    var lockedOrSaving: Bool { override ?? (locked || saver) }

    /// Listens for macOS announcing lock, unlock and the screen saver. `heard` gets the
    /// notification's name, on the main thread.
    func listen(_ heard: @escaping (String) -> Void) {
        let names = ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked",
                     "com.apple.screensaver.didstart", "com.apple.screensaver.didstop"]
        DispatchQueue.main.async {
            let center = DistributedNotificationCenter.default()
            self.observers = names.map { name in
                center.addObserver(forName: NSNotification.Name(name), object: nil, queue: nil) { _ in heard(name) }
            }
        }
    }

    /// One of the notifications above.
    func heard(_ name: String) {
        switch name {
        case "com.apple.screensaver.didstart": saver = true
        case "com.apple.screensaver.didstop": saver = false
        case "com.apple.screenIsLocked": lockedHint = true
        case "com.apple.screenIsUnlocked": saver = false; lockedHint = false
        default: break
        }
        checked = -.infinity        // ask the window server again straight away
    }

    /// What WallpaperAgent just said about a surface. `idle` is deliberately ignored, because
    /// System Settings' preview uses it too. `locked` counts only where the session state is
    /// hidden from this process.
    func reported(mode: String, active: Bool) {
        guard active else { return }
        switch mode {
        case "locked": lockedHint = true
        case "default": saver = false; lockedHint = false       // the desktop is in front
        default: break
        }
    }

    /// The window server's own answer, asked at most once a second.
    private func sessionLocked() -> Bool? {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - checked >= 1 else { return session }
        checked = now
        let was = session
        session = readLock()
        if was == true, session == false { saver = false; lockedHint = false }      // just unlocked
        return session
    }
}
