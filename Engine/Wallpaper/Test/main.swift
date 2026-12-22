// Drives the extension's own code over a real XPC connection with the system's protocol
// and types, without touching the wallpaper. build.sh runs it. Usage: WallpaperTest <folder>
import AppKit

setvbuf(stdout, nil, _IONBF, 0)
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
var failures = 0
func check(_ ok: Bool, _ what: String) {
    print(ok ? "  ok    \(what)" : "  FAIL  \(what)")
    if !ok { failures += 1 }
}
func onStage<T>(_ work: (Stage) -> T) -> T { Stage.queue.sync { work(.shared) } }
let lockMotion = SCENE_LOCK_MOTION != 0
let saverOnly = SCENE_SAVER_ONLY != 0
let desktopMoves = SCENE_DESKTOP_MOVES != 0

precondition(dlopen(HostProtocol.framework, RTLD_NOW) != nil)
check(HostProtocol.missing(from: Handler.self) == [], "answers every method macOS requires")

// The clock
var clock = SceneClock(time: SceneClock.period - 0.1)
clock.running = true
for _ in 0..<Int((SceneClock.speedUp + 1) * 30) { clock.advance(by: 1.0 / 30) }
check(clock.speed == 1, "reaches full speed")
check(clock.time < SceneClock.speedUp + 1, "wraps after LOOP_SECONDS")
clock.running = false
var largest = 0.0, last = clock.speed
for _ in 0..<Int((SceneClock.slowDown + 0.4) * 30) { clock.advance(by: 1.0 / 30); largest = max(largest, last - clock.speed); last = clock.speed }
check(clock.atRest, "comes to rest")
check(largest < 1.6 / (SceneClock.slowDown * 30), "slows smoothly")
let resting = clock.time
clock.advance(by: 5)
check(clock.time == resting, "holds its moment while at rest")

// Test both window server states independently of the running desktop session.
var simulatedLock = false
let presence = Presence(readLock: { simulatedLock })
check(!presence.lockedOrSaving, "an unlocked Mac is neither locked nor saving")
presence.reported(mode: "idle", active: true)
check(!presence.lockedOrSaving, "a surface marked idle is not proof of the screen saver (System Settings' preview uses one)")
presence.heard("com.apple.screensaver.didstart")
check(presence.lockedOrSaving, "macOS announcing the screen saver counts")
presence.reported(mode: "default", active: true)
check(!presence.lockedOrSaving, "the desktop coming to the front ends it")
presence.heard("com.apple.screensaver.didstart")
presence.heard("com.apple.screenIsUnlocked")
check(!presence.lockedOrSaving, "unlocking ends it")

simulatedLock = true
presence.heard("com.apple.screenIsLocked")
check(presence.lockedOrSaving, "the window server confirms a lock")
presence.reported(mode: "default", active: true)
check(presence.lockedOrSaving, "a desktop request cannot override a real lock")
simulatedLock = false
presence.heard("com.apple.screenIsUnlocked")
check(!presence.lockedOrSaving, "window server unlock clears lock and saver flags")
let hidden = Presence(readLock: { nil })
hidden.reported(mode: "locked", active: true)
check(hidden.locked, "hidden window server state uses the lock hint")
hidden.heard("com.apple.screenIsUnlocked")
check(!hidden.lockedOrSaving, "unlock clears the fallback hint")

// Surfaces, driven the way WallpaperAgent drives them. Presence is set by hand, as macOS would.
onStage { $0.presence.override = false }
check(onStage { $0.renderer != nil }, "shader compiles")
let id = UUID()
var request = HostRequest()
request.size = CGSize(width: 960, height: 540)
request.scale = 2
request.location = .random
let context = onStage { $0.acquire(id, request: request) }
check((context ?? 0) != 0, "gives a remote context")
check(onStage { $0.acquire(id, request: request) } == context, "asking again gives the same context")
check(onStage { !$0.surfaces[id]!.needsStill || desktopMoves }, "has a picture before it is shown")
if !desktopMoves { check(onStage { $0.clock.atRest }, "is still on the desktop") }
let before = onStage { $0.clock.time }

var locked = HostRequest(); locked.mode = "locked"
onStage { $0.presence.override = true; $0.update(id, request: locked) }
if saverOnly {
    check(onStage { $0.clock.atRest && $0.clock.time == before }, "locking alone leaves the wallpaper still")
    var saver = HostRequest(); saver.mode = "idle"
    onStage { $0.update(id, request: saver) }
}
if lockMotion {
    let seed = onStage { $0.sessionSeed }
    check(onStage { $0.clock.running }, "locking starts animation without waiting for the saver")
    var off = locked; off.active = false
    var on = locked; on.active = true
    onStage { $0.handlePresence("com.apple.screenIsLocked"); $0.update(id, request: off) }
    check(onStage { $0.clock.atRest }, "inactive lock surface stops drawing")
    onStage { $0.update(id, request: on) }
    check(onStage { $0.clock.running && $0.sessionSeed == seed }, "reactivating the lock screen resumes the same schedule")
}
let watched = SceneClock.speedUp + 2
Thread.sleep(forTimeInterval: watched)
var moved = onStage { $0.clock.time } - before
if moved < 0 { moved += SceneClock.period }
let expected = desktopMoves ? watched : watched - SceneClock.speedUp / 2     // the ramp covers half its length
check(abs(moved - expected) < 0.8, "moves during the selected animation mode (\(String(format: "%.2f", moved)) s of scene in \(watched) s, expected about \(String(format: "%.2f", expected)))")
if saverOnly {
    let firstSeed = onStage { $0.sessionSeed }
    onStage { $0.handlePresence("com.apple.screensaver.didstop") }
    check(onStage { $0.heldSeed == firstSeed }, "wake keeps the session seed")
    check(onStage { $0.clock.atRest }, "a stop notification freezes a lingering saver surface")
    var resumed = HostRequest(); resumed.mode = "idle"
    onStage { $0.update(id, request: resumed) }
    let secondSeed = onStage { $0.sessionSeed }
    check(firstSeed != secondSeed, "the next saver run has a new schedule")
    onStage { $0.update(id, request: resumed) }
    check(onStage { $0.sessionSeed == secondSeed }, "a repeated request preserves the running schedule")
    Thread.sleep(forTimeInterval: 0.4)
    let last = onStage { stage -> Double in
        let time = stage.clock.time
        stage.update(id, request: locked)
        return time
    }
    Thread.sleep(forTimeInterval: 0.3)
    check(onStage { $0.clock.atRest && $0.clock.time == last && $0.held == last && !$0.surfaces[id]!.needsStill },
          "wake freezes the exact last saver frame on the lock screen")
}
if lockMotion {
    let seed = onStage { $0.sessionSeed }
    var idle = HostRequest(); idle.mode = "idle"
    onStage { $0.update(id, request: idle); $0.update(id, request: locked) }
    check(onStage { $0.clock.running && $0.sessionSeed == seed }, "saver and lock screen share a continuous session")
    let last = onStage { stage -> Double in
        let t = stage.clock.time
        stage.presence.override = false
        stage.handlePresence("com.apple.screenIsUnlocked")
        return t
    }
    check(onStage { $0.clock.atRest && $0.held == last && $0.heldSeed == seed },
          "unlock immediately freezes the exact last frame even with a lingering lock surface")
    onStage { $0.presence.override = true; $0.update(id, request: locked) }
    check(onStage { $0.clock.running && $0.sessionSeed != seed }, "a fresh lock starts a new schedule")
    Thread.sleep(forTimeInterval: 0.25)
}
var desktop = HostRequest(); desktop.mode = "default"
onStage { $0.presence.override = false; $0.update(id, request: desktop) }
Thread.sleep(forTimeInterval: (saverOnly || lockMotion) ? 1.5 : SceneClock.slowDown + 1.5)
if desktopMoves {
    check(onStage { !$0.clock.atRest }, "keeps moving on the desktop (DESKTOP=move)")
} else {
    check(onStage { $0.clock.atRest && !$0.surfaces[id]!.needsStill }, "settles on the desktop with a full-quality frame")

    // The bug this guards against: System Settings' screen saver preview, or a lock-screen
    // surface left open after unlocking, made the desktop animate. Neither is confirmed by macOS.
    let desktopSeed = onStage { $0.heldSeed }
    let desktopMoment = onStage { $0.clock.time }
    let preview = UUID()
    var previewRequest = request; previewRequest.mode = "idle"
    _ = onStage { $0.acquire(preview, request: previewRequest) }
    Thread.sleep(forTimeInterval: 1.5)
    check(onStage { !$0.clock.atRest }, "a preview in System Settings still animates")
    check(onStage { !$0.surfaces[id]!.needsStill }, "the desktop does not move while a preview plays")
    // A preview tick can reuse the renderer as soon as we leave Stage.queue.
    check(onStage { stage in
        stage.snapshot(id) != nil && stage.renderer?.sessionSeed == desktopSeed
    }, "a desktop snapshot uses the held schedule during a preview")
    onStage { $0.invalidate(preview) }
    Thread.sleep(forTimeInterval: (saverOnly || lockMotion) ? 1.5 : SceneClock.slowDown + 1.5)
    check(onStage { $0.clock.atRest && $0.clock.time == desktopMoment && $0.held == desktopMoment && $0.heldSeed == desktopSeed },
          "the desktop keeps its moment after a preview")
}

// The same handler over XPC
let listener = NSXPCListener.anonymous()
final class Accept: NSObject, NSXPCListenerDelegate {
    func listener(_: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: HostProtocol.incoming!)
        connection.exportedObject = Handler()
        connection.resume()
        return true
    }
}
let accept = Accept()
listener.delegate = accept
listener.resume()
let connection = NSXPCConnection(listenerEndpoint: listener.endpoint)
connection.remoteObjectInterface = NSXPCInterface(with: HostProtocol.incoming!)
connection.resume()
@objc protocol Calls {
    @objc(provideSettingsViewModelsWithContentTypes:reply:) func settings(_: AnyObject?, reply: @escaping (AnyObject?, NSError?) -> Void)
    @objc(isChoiceDownloadedWith:reply:) func downloaded(_: AnyObject?, reply: @escaping (NSNumber?, NSError?) -> Void)
    @objc(canSkipShuffledContentWithId:reply:) func canSkip(_: AnyObject?, reply: @escaping (Bool, NSError?) -> Void)
}
let done = DispatchSemaphore(value: 0)
let remote = unsafeBitCast(connection.remoteObjectProxyWithErrorHandler { print("  xpc: \($0)"); done.signal() } as AnyObject, to: Calls.self)
var downloaded: NSNumber?
remote.downloaded(nil) { value, _ in downloaded = value; done.signal() }
_ = done.wait(timeout: .now() + 10)
check(downloaded == true, "replies over XPC")
var skip = true
remote.canSkip(nil) { value, _ in skip = value; done.signal() }
_ = done.wait(timeout: .now() + 10)
check(!skip, "replies over XPC with a plain Bool")

// Objects the system has to accept
let models = onStage { makeSettings(renderer: $0.renderer!, folder: folder) }
check(models.map { NSStringFromClass(type(of: $0)).contains("WallpaperSettingsViewModelsXPC") } == true, "macOS accepts the Settings entry")
var decoded = ""
if let models { dump(models, to: &decoded) }
check(decoded.contains("WallpaperTypes.WallpaperSettingsItem(id: \(SCENE_KEY)") && decoded.contains("tile-"), "Settings entry has its tile")
for location in Location.allCases {
    check(decoded.contains(location.key) && decoded.contains(location.label), "Settings offers \(location.label)")
    let choice = HostRequest(["configuration": Data(location.key.utf8)])
    check(choice.location == location, "reads \(location.label) from a configuration")
    onStage { $0.update(id, request: choice); $0.update(id, request: HostRequest()); _ = $0.snapshot(id) }
    check(onStage { $0.renderer?.marina == location.usesMarina(seed: $0.heldSeed) }, "renders the selected location for \(location.label)")
    check(onStage { $0.surfaces[id]?.location == location }, "mode updates retain \(location.label)")
}
check(!Location.random.usesMarina(seed: 2) && Location.random.usesMarina(seed: 3), "random playback follows the saved session seed")
onStage { $0.update(id, request: HostRequest(Location.palma.key)) }
for mode in PickerMode.allCases {
    let result = onStage { stage -> Bool in
        stage.applyPicker(mode)
        guard stage.snapshot(id) != nil else { return false }
        let expected = mode == .marina || (mode == .random && stage.heldSeed & 1 == 1)
        return stage.renderer?.marina == expected
    }
    check(result, "app picker applies \(mode.title)")
}
check(makeRemoteContext(context ?? 0) != nil, "makes the reply for a context")
if let surface = onStage({ $0.snapshot(id) }) {
    check(makeSnapshot(surface) != nil, "makes the reply for a snapshot")
    let image = CIImage(ioSurface: surface)
    let file = folder.appending(path: "held-frame.png")
    try CIContext().writePNGRepresentation(of: image, to: file, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    print("  held frame: \(file.path)")
} else { check(false, "takes a snapshot") }

UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
print(failures == 0 ? "All checks passed." : "\(failures) check(s) failed.")
exit(failures == 0 ? 0 : 1)
