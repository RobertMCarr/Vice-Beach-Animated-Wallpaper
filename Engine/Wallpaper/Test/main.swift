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

// How Presence reads macOS. The test Mac is unlocked, so only the screen saver signals change it.
let presence = Presence()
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

// Surfaces, driven the way WallpaperAgent drives them. Presence is set by hand, as macOS would.
onStage { $0.presence.override = false }
check(onStage { $0.renderer != nil }, "shader compiles")
let id = UUID()
var request = HostRequest()
request.size = CGSize(width: 960, height: 540)
request.scale = 2
let context = onStage { $0.acquire(id, request: request) }
check((context ?? 0) != 0, "gives a remote context")
check(onStage { $0.acquire(id, request: request) } == context, "asking again gives the same context")
check(onStage { !$0.surfaces[id]!.needsStill || desktopMoves }, "has a picture before it is shown")
if !desktopMoves { check(onStage { $0.clock.atRest }, "is still on the desktop") }
let before = onStage { $0.clock.time }

var locked = HostRequest(); locked.mode = "locked"
onStage { $0.presence.override = true; $0.update(id, request: locked) }
let watched = SceneClock.speedUp + 2
Thread.sleep(forTimeInterval: watched)
var moved = onStage { $0.clock.time } - before
if moved < 0 { moved += SceneClock.period }
let expected = desktopMoves ? watched : watched - SceneClock.speedUp / 2     // the ramp covers half its length
check(abs(moved - expected) < 0.8, "moves on the lock screen (\(String(format: "%.2f", moved)) s of scene in \(watched) s, expected about \(String(format: "%.2f", expected)))")
var desktop = HostRequest(); desktop.mode = "default"
onStage { $0.presence.override = false; $0.update(id, request: desktop) }
Thread.sleep(forTimeInterval: SceneClock.slowDown + 1.5)
if desktopMoves {
    check(onStage { !$0.clock.atRest }, "keeps moving on the desktop (DESKTOP=move)")
} else {
    check(onStage { $0.clock.atRest && !$0.surfaces[id]!.needsStill }, "settles on the desktop with a full-quality frame")

    // The bug this guards against: System Settings' screen saver preview, or a lock-screen
    // surface left open after unlocking, made the desktop animate. Neither is confirmed by macOS.
    let desktopMoment = onStage { $0.clock.time }
    let preview = UUID()
    var previewRequest = request; previewRequest.mode = "idle"
    _ = onStage { $0.acquire(preview, request: previewRequest) }
    Thread.sleep(forTimeInterval: 1.5)
    check(onStage { !$0.clock.atRest }, "a preview in System Settings still animates")
    check(onStage { !$0.surfaces[id]!.needsStill }, "the desktop does not move while a preview plays")
    onStage { $0.invalidate(preview) }
    Thread.sleep(forTimeInterval: SceneClock.slowDown + 1.5)
    check(onStage { $0.clock.atRest && $0.clock.time == desktopMoment && $0.held == desktopMoment },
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
