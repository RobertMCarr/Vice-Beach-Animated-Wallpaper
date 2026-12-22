import Foundation

// No payloads cross the sandbox boundary. Each message names one of four
// fixed modes. The extension owns the saved choice and acknowledges changes.
enum PickerMode: Int, CaseIterable {
    case palma, marina, random, system
    var title: String { ["Palma Motel", "Marina", "Random on Play", "Use System Settings"][rawValue] }
    var select: Notification.Name { Notification.Name(PickerChannel.prefix + ".select.\(rawValue)") }
    var current: Notification.Name { Notification.Name(PickerChannel.prefix + ".current.\(rawValue)") }
}
enum PickerChannel {
    static let prefix = SCENE_APP_ID + ".locations.\(getuid())"
    static let query = Notification.Name(prefix + ".query")
    static func send(_ name: Notification.Name) {
        notify_post(name.rawValue)
    }

    // Both listeners live for the lifetime of their process.
    static func listen(_ name: Notification.Name, on queue: DispatchQueue, _ handler: @escaping () -> Void) -> Int32 {
        var token: Int32 = 0
        notify_register_dispatch(name.rawValue, &token, queue) { _ in handler() }
        return token
    }
}
