import ExtensionFoundation
import Foundation

struct Configuration: AppExtensionConfiguration {
    func accept(connection: NSXPCConnection) -> Bool { acceptHost(connection) }
}

// build.sh links with -e _NSExtensionMain, the entry point Xcode gives extensions. Without it
// the process starts but never takes WallpaperAgent's connection.
@main
final class SceneWallpaperExtension: AppExtension {
    init() {
        if dlopen(HostProtocol.framework, RTLD_NOW) == nil { log.error("WallpaperExtensionKit did not load") }
        let missing = HostProtocol.missing(from: Handler.self)
        if !missing.isEmpty { log.error("Not answered: \(missing.joined(separator: ", "), privacy: .public)") }
        Stage.queue.async { _ = Stage.shared }      // compile the shader before the first request
    }
    var configuration: Configuration { Configuration() }
}
