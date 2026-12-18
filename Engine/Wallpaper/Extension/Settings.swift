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
private func thumbnail(_ renderer: SCRenderer, in folder: URL) -> URL? {
    let url = folder.appending(path: "tile-\(SCENE_BUILD).png")
    if FileManager.default.fileExists(atPath: url.path) { return url }
    let old = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    for file in old where file.lastPathComponent.hasPrefix("tile-") && file.pathExtension == "png" {
        try? FileManager.default.removeItem(at: file)
    }
    guard let image = renderer.newImage(withWidth: 960, height: 540, time: Float(SCENE_TILE_TIME)),
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return nil }
    do { try data.write(to: url, options: .atomic) } catch {
        log.error("Could not write the tile: \(error)")
        return nil
    }
    return url
}

/// Archives our own structs, then reads them back as the system's class. Both halves happen
/// right here, so nothing from outside is ever decoded without secure coding.
func makeSettings(renderer: SCRenderer, folder: URL = .documentsDirectory) -> AnyObject? {
    guard let tile = thumbnail(renderer, in: folder), let provider = Bundle.main.bundleIdentifier,
          let type = objc_getClass("WallpaperSettingsViewModelsXPC") as? AnyClass else { return nil }
    let key = SCENE_KEY
    let picture: Picture = ["image": ["url": tile]]
    let id = ChoiceID(id: key, descriptor: .init(provider: provider, identifier: key, configuration: Data(key.utf8)))
    let choice = Choice(id: id, provider: provider, identifier: key, name: SCENE_NAME,
                        localizedDescription: SCENE_DESCRIPTION, thumbnail: picture)
    let item = Item(id: id, localizedName: SCENE_NAME, thumbnail: picture, choice: choice)
    let model = ViewModel(groups: [Group(id: Name(id: key), items: [item], localizedName: SCENE_NAME)])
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
