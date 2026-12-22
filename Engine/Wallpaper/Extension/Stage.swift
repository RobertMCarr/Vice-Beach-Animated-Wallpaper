import Foundation
import os

let log = Logger(subsystem: SCENE_APP_ID, category: "extension")

/// Owns every surface and the one clock they share, so all displays show the same moment.
/// Everything here runs on `queue`.
///
/// Two kinds of motion:
/// - Confirmed: macOS says the Mac is locked or the screen saver is on (`Presence`), or
///   DESKTOP=move. In saver-only mode only idle surfaces move, and when it ends the desktop holds the new moment.
/// - Unconfirmed: a surface asks to move but macOS confirms nothing. System Settings' preview
///   does this with a full-size `idle` surface, and so may a lock-screen surface left open
///   after unlocking. Only that surface moves, for at most `unconfirmedLimit` seconds; the
///   desktop keeps its frame, and the scene returns to the desktop's moment afterwards.
final class Stage {
    static let queue = DispatchQueue(label: SCENE_APP_ID, qos: .userInteractive)
    static let shared = Stage()
    static let grace = 15.0             // a display that sleeps and wakes asks for the same surface again
    static let unconfirmedLimit = 60.0  // seconds a preview may animate after the last request
    private static let heldKey = "heldTime"

    private static let seedKey = "heldSessionSeed"
    private(set) var sessionSeed: UInt32
    private(set) var heldSeed: UInt32
    let renderer = SCRenderer(bundle: .main)
    let presence = Presence()
    private var pickerObservers: [Int32] = []
    private(set) var pickerMode = PickerMode.system
    private static let pickerKey = "selectedLocation"
    var whenAtRest: [ObjectIdentifier: () -> Void] = [:]    // one for each connection
    private(set) var surfaces: [UUID: Surface] = [:]
    private(set) var clock: SceneClock
    private(set) var held: Double               // the moment the desktop shows
    private var confirmed = false               // the current motion was confirmed at some point
    private var lastRequest = 0.0
    private var timer: DispatchSourceTimer?
    private var lastTick = 0.0
    private var wasRunning = false
    private var suspendedLock = false
    private let instantHold = SCENE_SAVER_ONLY != 0 || SCENE_LOCK_MOTION != 0

    private init() {
        // The desktop keeps its moment across restarts. The first run starts at START_TIME.
        held = UserDefaults.standard.object(forKey: Self.heldKey) as? Double ?? SCENE_START_TIME
        heldSeed = UInt32(truncatingIfNeeded: UserDefaults.standard.integer(forKey: Self.seedKey))
        sessionSeed = heldSeed
        clock = SceneClock(time: held)
        renderer?.sessionSeed = heldSeed
        if let stored = UserDefaults.standard.object(forKey: Self.pickerKey) as? Int {
            pickerMode = PickerMode(rawValue: stored) ?? .system
        }
        if Bundle.main.bundleIdentifier == SCENE_APP_ID + ".extension" {
            for mode in PickerMode.allCases {
                pickerObservers.append(PickerChannel.listen(mode.select, on: Stage.queue) { [weak self] in
                    self?.applyPicker(mode)
                })
            }
            pickerObservers.append(PickerChannel.listen(PickerChannel.query, on: Stage.queue) { [weak self] in
                if let self { PickerChannel.send(self.pickerMode.current) }
            })
        }
        presence.listen { [weak self] name in
            Stage.queue.async {
                log.notice("Heard \(name, privacy: .public)")
                self?.handlePresence(name)
            }
        }
    }

    func applyPicker(_ mode: PickerMode) {
        pickerMode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: Self.pickerKey)
        surfaces.values.forEach { $0.requestStill() }
        refresh()
        log.notice("Applied location picker mode \(mode.title, privacy: .public)")
        if !pickerObservers.isEmpty { PickerChannel.send(mode.current) }
    }

    func handlePresence(_ name: String) {
        presence.heard(name)
        // WallpaperAgent can leave a saver or lock surface open across unlock.
        if instantHold && name == "com.apple.screenIsUnlocked" {
            suspendedLock = false
            for surface in surfaces.values where surface.mode == "idle" || surface.mode == "locked" {
                surface.mode = "default"
            }
        } else if instantHold && name == "com.apple.screensaver.didstop" {
            for surface in surfaces.values where surface.mode == "idle" {
                surface.mode = SCENE_LOCK_MOTION != 0 && presence.locked ? "locked" : "default"
            }
        }
        refresh()
    }

    func acquire(_ id: UUID, request: HostRequest) -> UInt32? {
        let size = request.size ?? CGSize(width: 1920, height: 1080)
        let scale = request.scale ?? 2
        let surface: Surface
        if let known = surfaces[id] {
            known.teardown?.cancel()
            known.teardown = nil
            known.resize(to: size, scale: scale)
            surface = known
        } else {
            guard let renderer, let made = Surface(renderer: renderer, displayID: request.displayID, size: size, scale: scale) else {
                log.error("Could not create a surface")
                return nil
            }
            surfaces[id] = made
            surface = made
        }
        if let location = request.location { surface.location = location }
        surface.mode = request.mode ?? "default"
        surface.active = request.active ?? true
        presence.reported(mode: surface.mode, active: surface.active)
        lastRequest = ProcessInfo.processInfo.systemUptime
        // Have a picture ready before WallpaperAgent swaps us in, or it flashes black.
        if surface.needsStill { surface.drawStill(time: moment(for: surface)) }
        log.notice("Location \(surface.location.label, privacy: .public)")
        log.notice("Acquired \(Self.name(id), privacy: .public) \(Int(surface.pixels.width))x\(Int(surface.pixels.height)) \(surface.mode, privacy: .public)")
        refresh()
        return surface.contextID
    }

    func update(_ id: UUID, request: HostRequest) {
        guard let surface = surfaces[id] else { return }
        if let location = request.location { surface.location = location }
        if let mode = request.mode { surface.mode = mode }
        if let active = request.active { surface.active = active }
        if let size = request.size, let scale = request.scale { surface.resize(to: size, scale: scale) }
        presence.reported(mode: surface.mode, active: surface.active)
        lastRequest = ProcessInfo.processInfo.systemUptime
        log.notice("Updated \(Self.name(id), privacy: .public) \(surface.mode, privacy: .public) active=\(surface.active)")
        refresh()
    }

    func invalidate(_ id: UUID) {
        guard let surface = surfaces[id] else { return }
        surface.active = false
        surface.teardown?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.surfaces.removeValue(forKey: id)?.invalidate()
            self?.refresh()
        }
        surface.teardown = work
        Self.queue.asyncAfter(deadline: .now() + Self.grace, execute: work)
        log.notice("Released \(Self.name(id), privacy: .public)")
        refresh()
    }

    func snapshot(_ id: UUID) -> IOSurface? {
        guard let surface = surfaces[id] else { return nil }
        return surface.snapshot(time: moment(for: surface))
    }

    /// Whether this surface shows the moving scene right now.
    private func moves(_ surface: Surface) -> Bool {
        !clock.atRest && ((confirmed && !instantHold) || surface.wantsMotion)
    }

    /// The moment a surface shows: the moving scene, or the desktop's held moment.
    private func moment(for surface: Surface) -> Float {
        // Encoding is serial on Stage.queue. A preview can share this renderer
        // with desktop snapshot requests without changing the frozen image.
        let moving = moves(surface)
        let seed = moving ? sessionSeed : heldSeed
        renderer?.sessionSeed = seed
        let location = Location(rawValue: pickerMode.rawValue) ?? surface.location
        renderer?.marina = location.usesMarina(seed: seed)
        return Float(moving ? clock.time : held)
    }

    /// Works out whether the scene should move, and runs the frame timer only while needed.
    func refresh() {
        let heat = ProcessInfo.processInfo.thermalState
        let now = ProcessInfo.processInfo.systemUptime
        let desktopMotion = surfaces.values.contains { $0.wantsMotion && $0.mode == "default" }     // DESKTOP=move
        let otherMotion = surfaces.values.contains { $0.wantsMotion && $0.mode != "default" }
        let isConfirmed = desktopMotion || (otherMotion && presence.lockedOrSaving)
        let unconfirmed = otherMotion && !isConfirmed && now - lastRequest < Self.unconfirmedLimit
        clock.running = heat != .serious && heat != .critical && (isConfirmed || unconfirmed)
        // macOS temporarily deactivates the lock surface while displays sleep.
        // Resume that session without changing weather or cars when it returns.
        if clock.running && !wasRunning && !(suspendedLock && isConfirmed) {
            let previous = sessionSeed
            repeat { sessionSeed = UInt32.random(in: 1...UInt32.max) }
            while sessionSeed == previous || sessionSeed == heldSeed
        }
        if clock.running { suspendedLock = false }
        // Hold the last frame even when macOS swaps to a separate desktop surface.
        if instantHold && wasRunning && !clock.running {
            suspendedLock = SCENE_LOCK_MOTION != 0 && confirmed && presence.lockedOrSaving &&
                surfaces.values.contains { $0.mode == "locked" && !$0.active }
            clock.hold(at: clock.time)
            if confirmed { surfaces.values.forEach { $0.requestStill() } }
            finishMotion()
        }
        if clock.running, isConfirmed { confirmed = true }
        if clock.running != wasRunning {
            wasRunning = clock.running
            let why = !clock.running ? "" : isConfirmed ? " (confirmed)" : " (unconfirmed: that surface only)"
            log.notice("\(self.clock.running ? "Moving" : "Stopping", privacy: .public)\(why, privacy: .public): locked=\(self.presence.locked) saver=\(self.presence.saver) surfaces=\(self.surfaces.count)")
        }
        let busy = !clock.atRest || surfaces.values.contains { $0.active && $0.needsStill }
        if busy, timer == nil {
            lastTick = now
            let timer = DispatchSource.makeTimerSource(queue: Self.queue)
            timer.schedule(deadline: .now(), repeating: 1.0 / 60, leeway: .milliseconds(1))
            timer.setEventHandler { [weak self] in self?.tick() }
            self.timer = timer
            timer.resume()
        } else if !busy, let timer {
            timer.cancel()
            self.timer = nil
        }
    }

    private func finishMotion() {
        if confirmed {
            held = clock.time
            heldSeed = sessionSeed
            UserDefaults.standard.set(Int(heldSeed), forKey: Self.seedKey)
            UserDefaults.standard.set(held, forKey: Self.heldKey)
            log.notice("Holding \(self.held, format: .fixed(precision: 1)) s")
            whenAtRest.values.forEach { $0() }
        } else {
            clock.hold(at: held)        // a preview does not change the desktop's moment
            log.notice("Unconfirmed motion ended; back to \(self.held, format: .fixed(precision: 1)) s")
        }
        renderer?.sessionSeed = heldSeed
        confirmed = false
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let wasMoving = !clock.atRest
        clock.advance(by: now - lastTick)
        lastTick = now
        if wasMoving, clock.atRest { finishMotion() }
        for surface in surfaces.values where surface.active {
            if moves(surface) { surface.drawMoving(time: moment(for: surface)) }
            else if surface.needsStill { surface.drawStill(time: moment(for: surface)) }
        }
        refresh()
    }

    /// A short, public form of a surface ID for the log.
    private static func name(_ id: UUID) -> String { String(id.uuidString.prefix(8)) }
}
