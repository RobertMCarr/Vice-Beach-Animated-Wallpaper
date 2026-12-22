import AppKit

// What System Settings > Wallpaper shows, in both the wallpaper and the screen saver lists.
// The shapes follow the private WallpaperTypes framework's own coding keys.

private typealias Case = [String: [String: String]]     // an enum case with no payload
private typealias Picture = [String: [String: URL]]

private struct ViewModels: Encodable { var desktop, screenSaver: ViewModel }
private struct ViewModel: Encodable {
    var groups: [Group]
    var refreshPolicy: Case = ["default": [:]]
    var isModificationDisabled = false
}
private struct Name: Encodable { var id: String }
private struct Group: Encodable {
    var id: Name
    var items: [Item]
    var localizedName: String
    var disposability: Case = ["none": [:]]
    var sortOrder = -90
    var sortID = Name(id: "com.apple.wallpaper.aerials")
    var shouldHideItemLabels = false
}
private struct ChoiceID: Encodable {
    struct Descriptor: Encodable {
        var provider: String
        var identifier: String
        var files: [URL] = []
        var configuration: Data
    }
    var id: String
    var descriptor: Descriptor
}
private struct Choice: Encodable {
    var id: ChoiceID
    var provider: String
    var identifier: String
    var name: String
    var localizedDescription: String
    var thumbnail: Picture
    var isDownloaded = true
    var options: [String] = []
}
private struct Item: Encodable {
    var id: ChoiceID
    var localizedName: String
    var thumbnail: Picture
    var choice: Choice
    var contentBadge: Case = ["dynamic": [:]]
    var showInTopLevel = true
    var sortOrder = 0
    var disposability: Case = ["none": [:]]
}

@objc(SCViewModelsArchive)
private final class ViewModelsArchive: NSObject, NSCoding {
    let models: ViewModels
    init(_ models: ViewModels) { self.models = models }
    required init?(coder: NSCoder) { nil }
    func encode(with coder: NSCoder) {
        try? (coder as? NSKeyedArchiver)?.encodeEncodable(models, forKey: "WallpaperSettingsViewModels")
    }
}

/// A picture for the tile, drawn once per build into our container, where Settings can read
/// it. The build stamp in the name means a changed scene gets a new tile, not a cached one.
private func thumbnail(_ renderer: SCRenderer, location: Location, in folder: URL) -> URL? {
    let url = folder.appending(path: "tile-\(location.rawValue)-\(SCENE_BUILD).png")
    if FileManager.default.fileExists(atPath: url.path) { return url }
    let saved = renderer.marina
    defer { renderer.marina = saved }
    renderer.marina = location == .marina
    guard let image = renderer.newImage(withWidth: 960, height: 540, time: Float(SCENE_TILE_TIME)) else { return nil }
    var tile = image
    if location == .random {
        renderer.marina = true
        guard let second = renderer.newImage(withWidth: 960, height: 540, time: 0),
              let ctx = CGContext(data: nil, width: 960, height: 540, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: 960, height: 540)
        ctx.draw(image, in: rect)
        ctx.move(to: CGPoint(x: 578, y: 540))
        ctx.addLine(to: CGPoint(x: 960, y: 540))
        ctx.addLine(to: CGPoint(x: 960, y: 0))
        ctx.addLine(to: CGPoint(x: 382, y: 0))
        ctx.closePath()
        ctx.clip()
        ctx.draw(second, in: rect)
        guard let both = ctx.makeImage() else { return nil }
        tile = both
    }
    guard let data = NSBitmapImageRep(cgImage: tile).representation(using: .png, properties: [:]) else { return nil }
    do { try data.write(to: url, options: .atomic) } catch {
        log.error("Could not write the tile: \(error)")
        return nil
    }
    return url
}

/// Archives our own structs, then reads them back as the system's class. Both halves happen
/// right here, so nothing from outside is ever decoded without secure coding.
func makeSettings(renderer: SCRenderer, folder: URL = .documentsDirectory) -> AnyObject? {
    guard let provider = Bundle.main.bundleIdentifier,
          let type = objc_getClass("WallpaperSettingsViewModelsXPC") as? AnyClass else { return nil }
    let existing = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    for file in existing where file.lastPathComponent.hasPrefix("tile-") && file.pathExtension == "png"
        && !file.lastPathComponent.hasSuffix("-\(SCENE_BUILD).png") {
        try? FileManager.default.removeItem(at: file)
    }
    var items: [Item] = []
    for location in Location.allCases {
        guard let tile = thumbnail(renderer, location: location, in: folder) else { return nil }
        let key = location.key
        let picture: Picture = ["image": ["url": tile]]
        let id = ChoiceID(id: key, descriptor: .init(provider: provider, identifier: key, configuration: Data(key.utf8)))
        let description = location == .random ? "Choose a location each time playback starts." : SCENE_DESCRIPTION
        let choice = Choice(id: id, provider: provider, identifier: key, name: location.label,
                            localizedDescription: description, thumbnail: picture)
        var item = Item(id: id, localizedName: location.label, thumbnail: picture, choice: choice)
        item.sortOrder = location.rawValue
        items.append(item)
    }
    let model = ViewModel(groups: [Group(id: Name(id: SCENE_KEY), items: items, localizedName: SCENE_NAME)])
    do {
        let data = try NSKeyedArchiver.archivedData(
            withRootObject: ViewModelsArchive(ViewModels(desktop: model, screenSaver: model)), requiringSecureCoding: false)
        let reader = try NSKeyedUnarchiver(forReadingFrom: data)
        reader.requiresSecureCoding = false
        reader.decodingFailurePolicy = .setErrorAndReturn
        reader.setClass(type, forClassName: "SCViewModelsArchive")
        let result = reader.decodeObject(forKey: NSKeyedArchiveRootObjectKey) as AnyObject?
        if let error = reader.error { throw error }
        return result
    } catch {
        log.error("Settings would not take the entry: \(error)")
        return nil
    }
}
