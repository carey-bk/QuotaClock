import AppKit
import CryptoKit
import Sparkle

/// Takes part in check-delta-update.py: an app that updates itself without asking, from a feed on this Mac.
/// "--key" prints a new private and public key instead.
final class Probe: NSObject, SPUUpdaterDelegate, SPUUserDriver {
    let comparison = ReleaseVersionComparison()
    var updater: SPUUpdater!
    func versionComparator(for updater: SPUUpdater) -> (any SUVersionComparison)? { comparison }
    func updater(_ updater: SPUUpdater, didFinishLoading appcast: SUAppcast) { comparison.load(appcast.items) }
    func bestValidUpdate(in appcast: SUAppcast, for updater: SPUUpdater) -> SUAppcastItem? { comparison.best(in: appcast) }
    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) { print("ERROR \(error)"); exit(1) }
    func run() {
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: self)
        do { try updater.start() } catch { print("ERROR \(error)"); exit(1) }
        updater.checkForUpdates()
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { print("TIMEOUT"); exit(2) }
    }
    func show(_ request: SPUUpdatePermissionRequest) async -> SUUpdatePermissionResponse { SUUpdatePermissionResponse(automaticUpdateChecks: false, sendSystemProfile: false) }
    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {}
    func showUpdateFound(with item: SUAppcastItem, state: SPUUserUpdateState) async -> SPUUserUpdateChoice { .install }
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}
    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) { print("CURRENT"); exit(1) }
    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) { print("ERROR \(error)"); exit(1) }
    func showDownloadInitiated(cancellation: @escaping () -> Void) {}
    func showDownloadDidReceiveExpectedContentLength(_ length: UInt64) {}
    func showDownloadDidReceiveData(ofLength length: UInt64) {}
    func showDownloadDidStartExtractingUpdate() {}
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showReadyToInstallAndRelaunch() async -> SPUUserUpdateChoice { .install }
    func showInstallingUpdate(withApplicationTerminated terminated: Bool, retryTerminatingApplication: @escaping () -> Void) {}
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }
    func showUpdateInFocus() {}
    func dismissUpdateInstallation() {}
}
@main struct Main {
    static func main() {
        if CommandLine.arguments.contains("--key") {
            let key = Curve25519.Signing.PrivateKey()
            print(key.rawRepresentation.base64EncodedString()); print(key.publicKey.rawRepresentation.base64EncodedString()); return
        }
        // The new version only says that it was started.
        if Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String == "101" {
            try? "101".write(to: Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("installed"), atomically: true, encoding: .utf8); return
        }
        let application = NSApplication.shared; application.setActivationPolicy(.prohibited)
        let probe = Probe(); probe.run()
        withExtendedLifetime(probe) { application.run() }
    }
}
