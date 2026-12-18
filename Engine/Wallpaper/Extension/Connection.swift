import Foundation
import Security

/// The system's own protocol objects, so argument and reply types always match this macOS.
enum HostProtocol {
    static let framework = "/System/Library/PrivateFrameworks/WallpaperExtensionKit.framework/WallpaperExtensionKit"
    static var incoming: Protocol? { NSProtocolFromString("_TtP21WallpaperExtensionKit29WallpaperExtensionXPCProtocol_") }
    static var outgoing: Protocol? { NSProtocolFromString("_TtP21WallpaperExtensionKit34WallpaperExtensionProxyXPCProtocol_") }

    /// Every required method the handler does not answer. Anything here means macOS has changed.
    static func missing(from type: AnyClass) -> [String] {
        guard let incoming else { return ["the protocol itself"] }
        var count: UInt32 = 0
        guard let list = protocol_copyMethodDescriptionList(incoming, true, true, &count) else { return [] }
        defer { free(list) }
        return (0..<Int(count)).compactMap { list[$0].name }
            .filter { class_getInstanceMethod(type, $0) == nil }.map(NSStringFromSelector)
    }
}

/// Only Apple's own processes may call in. NSXPCConnection.setCodeSigningRequirement would be
/// simpler, but crashes on the connections ExtensionKit hands over.
private func isApple(_ connection: NSXPCConnection) -> Bool {
    guard connection.responds(to: #selector(getter: NSXPCConnection.auditToken)) else { return false }
    var token = connection.auditToken
    let attributes = [kSecGuestAttributeAudit: withUnsafeBytes(of: &token) { Data($0) }] as CFDictionary
    var code: SecCode?
    var requirement: SecRequirement?
    guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess, let code,
          SecRequirementCreateWithString("anchor apple" as CFString, [], &requirement) == errSecSuccess else { return false }
    return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
}

func acceptHost(_ connection: NSXPCConnection) -> Bool {
    guard let incoming = HostProtocol.incoming, let outgoing = HostProtocol.outgoing else {
        log.error("This macOS does not have the wallpaper protocol")
        return false
    }
    guard isApple(connection) else {
        log.error("Refused a caller that is not part of macOS, pid \(connection.processIdentifier)")
        return false
    }
    connection.exportedInterface = NSXPCInterface(with: incoming)
    connection.exportedObject = Handler()
    connection.remoteObjectInterface = NSXPCInterface(with: outgoing)
    let key = ObjectIdentifier(connection)
    connection.invalidationHandler = { Stage.queue.async { Stage.shared.whenAtRest[key] = nil } }
    connection.resume()
    let proxy = connection.remoteObjectProxyWithErrorHandler { _ in } as AnyObject
    Stage.queue.async {
        // A new held frame makes WallpaperAgent's stored snapshots out of date.
        Stage.shared.whenAtRest[key] = { unsafeBitCast(proxy, to: SCWallpaperHost.self).invalidateSnapshots { _ in } }
    }
    return true
}
