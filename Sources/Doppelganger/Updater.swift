import AppKit
import Observation
import Sparkle

/// Checks the GitHub releases for a newer build (Sparkle, with the feed and key in Info.plist), downloads
/// it in the background, and offers it in the status menu instead of in Sparkle's windows. An update found
/// by a check the user asked for is installed right away.
@MainActor
@Observable
final class Updater: NSObject, SPUUserDriver {
    /// The version of a downloaded update waiting for the user to restart into it.
    private(set) var ready: String?
    private(set) var checking = false
    @ObservationIgnored private var install: ((SPUUserUpdateChoice) -> Void)?
    @ObservationIgnored private var version: String?
    /// The user asked for the update being downloaded.
    @ObservationIgnored private var userInitiated = false
    @ObservationIgnored private var updater: SPUUpdater!

    override init() {
        super.init()
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: nil)
        try? updater.start()
    }

    func checkForUpdates() { updater.checkForUpdates() }

    func restartToUpdate() { install?(.install) }

    // MARK: SPUUserDriver

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) { checking = true }

    /// Downloads a new update right away; one downloaded earlier waits for the user, unless they asked for it now.
    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        checking = false
        version = appcastItem.displayVersionString
        userInitiated = state.userInitiated
        if state.stage == .notDownloaded || userInitiated {
            reply(.install)
        } else {
            offer(reply)
        }
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        if userInitiated { reply(.install) } else { offer(reply) }
    }

    /// Check for Updates was chosen while an update found in the background downloads.
    func showUpdateInFocus() { userInitiated = true }

    private func offer(_ reply: @escaping (SPUUserUpdateChoice) -> Void) {
        install = reply
        ready = version
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        checking = false
        acknowledgement()
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        checking = false
        acknowledgement()
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {}
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {}
    func showDownloadDidReceiveData(ofLength length: UInt64) {}
    func showDownloadDidStartExtractingUpdate() {}
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {}

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }

    func dismissUpdateInstallation() {
        checking = false
        install = nil
        ready = nil
    }
}
