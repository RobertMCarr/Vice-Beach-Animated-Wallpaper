import Foundation

/// The scene's own time. It runs on the lock screen and as a screen saver, then eases to a
/// stop on the desktop, and later carries on from the moment it was holding.
struct SceneClock {
    static let period = SCENE_LOOP_SECONDS      // the scene repeats after this long
    static let speedUp = SCENE_EASE_IN          // seconds from still to full speed
    static let slowDown = SCENE_EASE_OUT        // seconds from full speed to still

    private(set) var time: Double
    private(set) var ramp = 0.0     // 0 still, 1 full speed
    var running = false

    init(time: Double) {
        self.time = time.isFinite ? time.truncatingRemainder(dividingBy: Self.period) : 0
    }

    var atRest: Bool { !running && ramp == 0 }
    var speed: Double { ramp * ramp * (3 - 2 * ramp) }

    /// Stops dead at `time`, for returning to the desktop's moment.
    mutating func hold(at time: Double) {
        self.time = time.truncatingRemainder(dividingBy: Self.period)
        ramp = 0
        running = false
    }

    mutating func advance(by elapsed: Double) {
        let dt = min(max(elapsed, 0), 0.1)      // a stall must not make the scene jump
        ramp = running ? min(1, ramp + dt / Self.speedUp) : max(0, ramp - dt / Self.slowDown)
        time = (time + dt * speed).truncatingRemainder(dividingBy: Self.period)
    }
}
