import Foundation

private let unavailable = NSError(domain: SCENE_APP_ID, code: 1)
typealias Done = (NSError?) -> Void
typealias Give = (AnyObject?, NSError?) -> Void

/// Answers WallpaperAgent. The selectors are those of the system's WallpaperExtensionXPCProtocol.
/// The build's test fails if macOS starts requiring a method that is not here.
final class Handler: NSObject {
    private func onStage(_ work: @escaping (Stage) -> Void) { Stage.queue.async { work(.shared) } }

    // MARK: Showing the wallpaper

    @objc(acquireWithId:request:reply:)
    func acquire(id: AnyObject?, request: AnyObject?, reply: @escaping Give) {
        onStage { stage in
            guard let id = id.flatMap({ firstUUID(in: $0) }),
                  let context = stage.acquire(id, request: HostRequest(request)),
                  let answer = makeRemoteContext(context) else { return reply(nil, unavailable) }
            reply(answer, nil)
        }
    }

    @objc(updateWithId:request:reply:)
    func update(id: AnyObject?, request: AnyObject?, reply: @escaping Done) {
        onStage { stage in
            if let id = id.flatMap({ firstUUID(in: $0) }) { stage.update(id, request: HostRequest(request)) }
            reply(nil)
        }
    }

    @objc(invalidateWithId:reply:)
    func invalidate(id: AnyObject?, reply: @escaping Done) {
        onStage { stage in
            if let id = id.flatMap({ firstUUID(in: $0) }) { stage.invalidate(id) }
            reply(nil)
        }
    }

    @objc(snapshotWithId:reply:)
    func snapshot(id: AnyObject?, reply: @escaping Give) {
        onStage { stage in
            let answer = id.flatMap { firstUUID(in: $0) }.flatMap { stage.snapshot($0) }.flatMap(makeSnapshot)
            reply(answer, answer == nil ? unavailable : nil)
        }
    }

    // MARK: System Settings

    @objc(provideSettingsViewModelsWithContentTypes:reply:)
    func settings(types: AnyObject?, reply: @escaping Give) {
        onStage { stage in
            let answer = stage.renderer.flatMap { makeSettings(renderer: $0) }
            reply(answer, answer == nil ? unavailable : nil)
        }
    }

    // MARK: Not used: there is one choice, always on this Mac, with nothing to shuffle or migrate

    @objc(isChoiceDownloadedWith:reply:)
    func isDownloaded(choice: AnyObject?, reply: @escaping (NSNumber?, NSError?) -> Void) { reply(true, nil) }
    @objc(downloadWithChoiceID:reply:)
    func download(choice: AnyObject?, reply: @escaping Done) -> Progress? { reply(nil); return nil }
    @objc(pauseDownloadFor:reply:) func pauseDownload(_: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(cancelDownloadFor:reply:) func cancelDownload(_: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(resumeDownloadFor:reply:) func resumeDownload(_: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(removeDownloadFor:reply:) func removeDownload(_: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(addChoiceRequestWithChoiceRequest:onBehalfOfProcess:reply:)
    func addChoice(_: AnyObject?, process: AnyObject?, reply: @escaping Give) { reply(nil, unavailable) }
    @objc(removeChoiceRequestWithChoiceRequest:reply:) func removeChoice(_: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(selectedChoicesDidChangeFor:reply:) func selectionChanged(_: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(restoreSelectedChoicesFor:reply:) func restoreSelection(_: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(invokeContextMenuActionWithMenuItemID:groupItemID:reply:)
    func menuAction(_: NSString?, group: NSString?, reply: @escaping Done) { reply(nil) }
    @objc(migrateSelectedChoiceFor:reply:) func migrateChoice(_: AnyObject?, reply: @escaping Give) { reply(nil, nil) }
    @objc(migrateFrom:to:reply:) func migrate(_: AnyObject?, to: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(skipShuffledContentWithId:reply:) func skip(_: AnyObject?, reply: @escaping Done) { reply(nil) }
    @objc(canSkipShuffledContentWithId:reply:)
    func canSkip(_: AnyObject?, reply: @escaping (Bool, NSError?) -> Void) { reply(false, nil) }
    @objc(handleDebugRequestFor:reply:) func debug(_: AnyObject?, reply: @escaping Give) { reply(nil, nil) }
    @objc(handleNotificationWithNamed:reply:) func notification(_: NSString?, reply: @escaping Done) { reply(nil) }
}
