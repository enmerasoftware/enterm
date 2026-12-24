import AppKit
import Sparkle

/// Updates come from the GitHub releases. Sparkle reads the appcast there and checks every download
/// against Enmera's public key in Info.plist before it replaces the app.
/// Only a distributed build carries a feed; a local or test build never asks to be replaced.
final class Updates: NSObject, ObservableObject, SPUUpdaterDelegate {
    static let shared = Updates()
    private var controller: SPUStandardUpdaterController?
    /// The version waiting on GitHub, for the mark on the top bar.
    @Published private(set) var waitingVersion: String?

    private var lookedAt = Date.distantPast
    /// How long a look at the feed holds.
    private static let every: TimeInterval = {
        #if DEBUG
        if let seconds = ProcessInfo.processInfo.environment["ENTERM_UPDATE_EVERY"].flatMap(TimeInterval.init) { return seconds }
        #endif
        return 60 * 60
    }()

    var available: Bool { controller != nil }

    func start() {
        guard controller == nil, Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        look()
    }

    /// Quietly, on launch and when the person comes back to Enterm: it only fills the mark, the question comes when
    /// they ask. Enterm stays open for days, so a look on launch alone finds a new version a day late. No timer.
    /// Once a version is known there is nothing more to look for, and Sparkle's own daily check keeps its turn:
    /// every look here puts that one off by a day.
    func look() {
        guard let updater = controller?.updater, waitingVersion == nil, !updater.sessionInProgress,
              Date().timeIntervalSince(lookedAt) >= Self.every else { return }
        lookedAt = Date()
        updater.checkForUpdateInformation()
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        waitingVersion = item.displayVersionString
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        waitingVersion = nil
    }

    @objc func check(_ sender: Any?) {
        controller?.checkForUpdates(sender)
    }
}
