import AppKit

final class Picker: NSObject, NSApplicationDelegate {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 752, height: 350),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
    var pending: PickerMode?
    var notified = false
    var buttons: [NSButton] = []
    var observers: [Int32] = []
    let status = NSTextField(labelWithString: "Connecting to the wallpaper…")

    func applicationDidFinishLaunching(_ notification: Notification) {
        window.title = SCENE_NAME
        let root = window.contentView!
        let title = NSTextField(labelWithString: "Choose a location")
        title.font = .systemFont(ofSize: 23, weight: .semibold)
        title.frame = NSRect(x: 24, y: 296, width: 650, height: 32)
        root.addSubview(title)
        let note = NSTextField(labelWithString: "Applies to the wallpaper and screen saver. Random on Play picks once per session.")
        note.frame = NSRect(x: 25, y: 268, width: 710, height: 22)
        root.addSubview(note)
        for mode in PickerMode.allCases {
            let button = NSButton(title: mode.title, target: self, action: #selector(choose(_:)))
            button.tag = mode.rawValue
            if mode == .system {
                button.frame = NSRect(x: 20, y: 13, width: 188, height: 34)
            } else {
                button.frame = NSRect(x: 21+238*mode.rawValue, y: 76, width: 234, height: 178)
                button.bezelStyle = .regularSquare
                button.imagePosition = .imageAbove
                button.imageScaling = .scaleProportionallyDown
                button.font = .systemFont(ofSize: 14, weight: .medium)
                button.image = Bundle.main.url(forResource: "choice-\(mode.rawValue)", withExtension: "png").flatMap { NSImage(contentsOf: $0) }
            }
            root.addSubview(button)
            buttons.append(button)
            observers.append(PickerChannel.listen(mode.current, on: .main) { [weak self] in
                self?.acknowledge(mode)
            })
        }
        let settings = NSButton(title: "Open Wallpaper Settings…", target: self, action: #selector(openSettings))
        settings.frame = NSRect(x: 502, y: 13, width: 230, height: 34)
        root.addSubview(settings)
        status.frame = NSRect(x: 25, y: 49, width: 710, height: 20)
        status.textColor = .secondaryLabelColor
        root.addSubview(status)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        PickerChannel.send(PickerChannel.query)
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self, !self.notified else { return }
            self.status.stringValue = "Select \(SCENE_NAME) in Wallpaper Settings to connect."
            PickerChannel.send(self.pending?.select ?? PickerChannel.query)
        }
    }

    @objc func choose(_ sender: NSButton) {
        guard let mode = PickerMode(rawValue: sender.tag) else { return }
        pending = mode
        notified = false
        status.stringValue = "Applying \(mode.title)…"
        PickerChannel.send(mode.select)
    }
    func acknowledge(_ mode: PickerMode) {
        if let pending, pending != mode { return }
        pending = nil
        notified = true
        status.stringValue = mode == .system ? "Following the selection in System Settings." : "Selected   ·   \(mode.title)"
        for button in buttons {
            button.contentTintColor = button.tag == mode.rawValue ? .controlAccentColor : nil
        }
    }
    @objc func openSettings() {
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
let app = NSApplication.shared
let picker = Picker()
app.setActivationPolicy(.regular)
app.delegate = picker
app.run()
