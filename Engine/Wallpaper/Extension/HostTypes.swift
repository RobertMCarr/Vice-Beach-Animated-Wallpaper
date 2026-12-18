import Foundation
import IOSurface

// WallpaperAgent speaks in private Swift types. These helpers read and make them without
// the missing headers, and return nil when a future macOS changes their shape.

/// First stored property called `label`, searching a few levels into `value`.
func field(_ label: String, in value: Any, depth: Int = 0) -> Any? {
    guard depth < 6 else { return nil }
    for child in Mirror(reflecting: value).children {
        if child.label == label { return child.value }
        if let found = field(label, in: child.value, depth: depth + 1) { return found }
    }
    return nil
}

func firstUUID(in value: Any, depth: Int = 0) -> UUID? {
    if let id = value as? UUID { return id }
    guard depth < 8 else { return nil }
    for child in Mirror(reflecting: value).children {
        if let found = firstUUID(in: child.value, depth: depth + 1) { return found }
    }
    return nil
}

private func caseName(_ value: Any) -> String {
    let mirror = Mirror(reflecting: value)
    return mirror.displayStyle == .enum ? mirror.children.first?.label ?? "\(value)" : "\(value)"
}

/// The parts of a creation or update request that matter here.
struct HostRequest {
    var size: CGSize?
    var scale: CGFloat?
    var displayID: UInt32?
    var mode: String?
    var active: Bool?

    init() {}
    init(_ request: Any?) {
        guard let request else { return }
        if let destination = field("destination", in: request) {
            size = field("size", in: destination) as? CGSize
            scale = field("scaleFactor", in: destination) as? CGFloat
            displayID = field("directDisplayID", in: destination) as? UInt32
        }
        mode = field("presentationMode", in: request).map(caseName)
        active = field("activityState", in: request).map { !caseName($0).contains("suspended") }
    }
}

/// Makes one of the host's reply objects, whose only content is a single stored value.
private func makeReply<T>(_ className: String, ivar name: String, storing value: T) -> AnyObject? {
    guard let type = objc_getClass(className) as? AnyClass,
          let ivar = class_getInstanceVariable(type, name),
          ivar_getOffset(ivar) + MemoryLayout<T>.size <= class_getInstanceSize(type),
          let object = class_createInstance(type, 0) as AnyObject? else {
        log.error("\(className, privacy: .public) is not what this version expects")
        return nil
    }
    Unmanaged.passUnretained(object).toOpaque().storeBytes(of: value, toByteOffset: ivar_getOffset(ivar), as: T.self)
    return object
}

func makeRemoteContext(_ contextID: UInt32) -> AnyObject? {
    makeReply("WallpaperRemoteContextXPC", ivar: "box", storing: contextID)
}

func makeSnapshot(_ surface: IOSurface) -> AnyObject? {
    let retained = Unmanaged.passRetained(surface)       // the reply object releases it
    if let reply = makeReply("WallpaperSnapshotXPC", ivar: "rawValue", storing: retained.toOpaque()) { return reply }
    retained.release()
    return nil
}
