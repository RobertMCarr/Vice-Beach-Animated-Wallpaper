// The app exists to carry the extension. Opening it shows where to choose the wallpaper.
import AppKit

NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!)
