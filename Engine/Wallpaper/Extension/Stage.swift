import Foundation
import os

let log = Logger(subsystem: SCENE_APP_ID, category: "extension")

/// Owns every surface and the one clock they share, so all displays show the same moment.
/// Everything here runs on `queue`.
///
/// Two kinds of motion:
/// - Confirmed: macOS says the Mac is locked or the screen saver is on (`Presence`), or
///   DESKTOP=move. Every surface moves, and when it ends the desktop holds the new moment.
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

    let renderer = SCRenderer(bundle: .main)
    let presence = Presence()
    var whenAtRest: [ObjectIdentifier: () -> Void] = [:]    // one for each connection
    private(set) var surfaces: [UUID: Surface] = [:]
    private(set) var clock: SceneClock
    private(set) var held: Double               // the moment the desktop shows
    private var confirmed = false               // the current motion was confirmed at some point
    private var lastRequest = 0.0
    private var timer: DispatchSourceTimer?
    private var lastTick = 0.0
    private var wasRunning = false

    private init() {
        // The desktop keeps its moment across restarts. The first run starts at START_TIME.
        held = UserDefaults.standard.object(forKey: Self.heldKey) as? Double ?? SCENE_START_TIME
        clock = SceneClock(time: held)
        presence.listen { [weak self] name in
            Stage.queue.async {
                log.notice("Heard \(name, privacy: .public)")
                self?.presence.heard(name)
                self?.refresh()
            }
        }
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
        surface.mode = request.mode ?? "default"
        surface.active = request.active ?? true
        presence.reported(mode: surface.mode, active: surface.active)
        lastRequest = ProcessInfo.processInfo.systemUptime
        // Have a picture ready before WallpaperAgent swaps us in, or it flashes black.
        if surface.needsStill { surface.drawStill(time: moment(for: surface)) }
        log.notice("Acquired \(Self.name(id), privacy: .public) \(Int(surface.pixels.width))x\(Int(surface.pixels.height)) \(surface.mode, privacy: .public)")
        refresh()
        return surface.contextID
    }

    func update(_ id: UUID, request: HostRequest) {
        guard let surface = surfaces[id] else { return }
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
        !clock.atRest && (confirmed || surface.wantsMotion)
    }

    /// The moment a surface shows: the moving scene, or the desktop's held moment.
    private func moment(for surface: Surface) -> Float {
        Float(clock.atRest || moves(surface) ? clock.time : held)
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
        if clock.running, isConfirmed { confirmed = true }
        if clock.running != wasRunning {
            wasRunning = clock.running
            let why = !clock.running ? "" : isConfirmed ? " (confirmed: everything moves)" : " (unconfirmed: that surface only)"
            log.notice("\(self.clock.running ? "Moving" : "Stopping", privacy: .public)\(why, privacy: .public): locked=\(self.presence.locked) saver=\(self.presence.saver) surfaces=\(self.surfaces.count)")
        }
        let busy = !clock.atRest || surfaces.values.contains { $0.active && $0.needsStill }
        if busy, timer == nil {
            lastTick = now
            let timer = DispatchSource.makeTimerSource(queue: Self.queue)
            timer.schedule(deadline: .now(), repeating: 1.0 / 30, leeway: .milliseconds(2))
            timer.setEventHandler { [weak self] in self?.tick() }
            self.timer = timer
            timer.resume()
        } else if !busy, let timer {
            timer.cancel()
            self.timer = nil
        }
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let wasMoving = !clock.atRest
        clock.advance(by: now - lastTick)
        lastTick = now
        if wasMoving, clock.atRest {
            if confirmed {
                held = clock.time
                UserDefaults.standard.set(held, forKey: Self.heldKey)
                log.notice("Holding \(self.held, format: .fixed(precision: 1)) s")
                whenAtRest.values.forEach { $0() }
            } else {
                clock.hold(at: held)        // a preview does not change the desktop's moment
                log.notice("Unconfirmed motion ended; back to \(self.held, format: .fixed(precision: 1)) s")
            }
            confirmed = false
        }
        for surface in surfaces.values where surface.active {
            if moves(surface) { surface.drawMoving(time: Float(clock.time)) }
            else if surface.needsStill { surface.drawStill(time: moment(for: surface)) }
        }
        refresh()
    }

    /// A short, public form of a surface ID for the log.
    private static func name(_ id: UUID) -> String { String(id.uuidString.prefix(8)) }
}
