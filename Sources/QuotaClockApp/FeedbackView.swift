import AppKit
import OSLog
import SwiftUI
import SystemConfiguration
import QuotaCore

enum ProjectLinks {
    static let website = URL(string: "https://carey-bk.github.io/QuotaClock/")!
    static let repository = URL(string: "https://github.com/carey-bk/QuotaClock")!
}

/// Something to say to the author. It goes on as an issue on GitHub that is filled in but not sent, with the error report
/// as an archive to drop into it. The app itself sends nothing.
struct FeedbackView: View {
    @ObservedObject var model: SnapshotController
    @State private var words = ""
    @State private var attaches = true
    @State private var report: FeedbackReport?
    @State private var reading = false
    /// Once the page has been opened: the archive that belongs to it.
    @State private var archive: URL?
    @State private var opened = false
    @State private var failed = false
    @FocusState private var writing: Bool
    @Environment(\.dismiss) private var dismiss
    private var t: WindowText { WindowText(language: model.preferences.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(t("Feedback")).font(.system(size: 16, weight: .semibold)).accessibilityAddTraits(.isHeader)
            editor
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Toggle(t("Attach an error report"), isOn: $attaches).toggleStyle(.checkbox)
                    Spacer(minLength: 0)
                    if attaches {
                        if report == nil { ProgressView().controlSize(.small) }
                        else { Button(t(reading ? "Hide" : "See what is in it")) { reading.toggle() }.buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(QuotaClockColors.accent) }
                    }
                }
                Text(t("Versions, the state of every source, the app's log of the last day and its crash reports. Names, email addresses, keys and quota figures are left out."))
                    .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if attaches, reading, let report { contents(report) }
            }
            Divider()
            if opened { next } else {
                Label(t("Opens a filled-in page on GitHub in your browser. You can still change it there before you send it. It needs a GitHub account, and everyone can read it."), systemImage: "globe")
                    .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if failed { Text(t("The report could not be packed. Please try again.")).font(.system(size: 11)).foregroundStyle(.secondary) }
            HStack {
                Button(t("Copy Report")) { copy() }.disabled(report == nil)
                Spacer()
                Button(t(opened ? "Done" : "Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(t(opened ? "Open Again…" : "Continue on GitHub")) { go() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    .disabled(words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (attaches && report == nil))
            }
        }
        .font(.system(size: 13)).padding(20).frame(width: 540)
        .task { model.inspectWidgets(); writing = true; report = await FeedbackCollector.report(model) }
    }
    private var editor: some View {
        TextEditor(text: $words).font(.system(size: 13)).scrollContentBackground(.hidden).focused($writing).padding(.horizontal, 5).padding(.vertical, 8).frame(height: 116)
            .overlay(alignment: .topLeading) {
                if words.isEmpty {
                    Text(t("What went wrong, or what is missing? What did you do just before?")).foregroundStyle(.tertiary).padding(.horizontal, 10).padding(.vertical, 8).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.12)))
            .accessibilityLabel(t("Feedback"))
    }
    private func contents(_ report: FeedbackReport) -> some View {
        ScrollView {
            // One text a file: a crash report has thousands of lines, of which the first tell what matters.
            VStack(alignment: .leading, spacing: 10) {
                ForEach(report.files, id: \.name) { file in
                    Text(file.name).font(.system(size: 10.5, weight: .semibold))
                    Text(file.text.count > 6_000 ? String(file.text.prefix(6_000)) + "\n…" : file.text).font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary).textSelection(.enabled)
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
        }.frame(height: 170).background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }
    @ViewBuilder private var next: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
            Text(t(archive == nil ? "The page is open in your browser. Look it over and send it there." : "The page is open in your browser. Drag the archive selected in the Finder into its text field, then send it there."))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let archive { Button(t("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([archive]) }.fixedSize() }
        }.font(.system(size: 12))
    }
    private func copy() {
        guard let report else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report.files.map { $0.name + "\n\n" + $0.text }.joined(separator: "\n\n"), forType: .string)
    }
    private func go() {
        failed = false
        let attached = attaches ? report : nil
        Task {
            if let attached {
                guard let made = await FeedbackCollector.pack(attached) else { failed = true; return }
                archive = made
            } else { archive = nil }
            var body = words.trimmingCharacters(in: .whitespacesAndNewlines)
            if let archive { body += "\n\n" + t("Drop %@ here.", archive.lastPathComponent) }
            body += "\n\n---\n" + FeedbackCollector.version
            let page = FeedbackReport.issue(repository: ProjectLinks.repository, title: FeedbackReport.title(words, else: t("Feedback")), body: body)
            #if ONBOARDING_PREVIEW
            print("feedback \(page.absoluteString)\narchive \(archive?.path ?? "none")")
            #else
            // The Finder first, so that the page ends up in front of it.
            if let archive { NSWorkspace.shared.activateFileViewerSelecting([archive]) }
            NSWorkspace.shared.open(page)
            #endif
            opened = true
        }
    }
}

@MainActor enum FeedbackCollector {
    static var version: String {
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        #if arch(arm64)
        let chip = "Apple silicon"
        #else
        let chip = "Intel"
        #endif
        return "QuotaClock \(AppVersion.display()) (\(build)) · macOS \(ProcessInfo.processInfo.operatingSystemVersionString) · \(chip)"
    }
    static func report(_ model: SnapshotController) async -> FeedbackReport {
        let summary = ([version, "language: \(model.preferences.language.rawValue)", "widget extension: \(model.widgetRegistered.map { $0 ? "registered" : "not registered" } ?? "not checked"), widgets: \(model.widgetInstances.map(String.init) ?? "?")",
                        "status: \(model.status)", "problem: \(model.error ?? "none")", ""] + model.sourceStates).joined(separator: "\n")
        let names = [NSUserName(), NSFullUserName()] + computerNames + model.accounts.flatMap { [$0.signature, $0.email].compactMap { $0 } } + model.customAPIs.map(\.name)
            + (model.snapshot?.providers.compactMap(\.nickname) ?? [])
        let scrub = FeedbackReport.Scrubber(names: names)
        return await Task.detached(priority: .userInitiated) {
            FeedbackReport(files: [.init(name: "summary.txt", text: scrub(summary)), .init(name: "log.txt", text: scrub(log()))] + crashes().enumerated().map { .init(name: "crash-\($0 + 1).txt", text: scrub.crash($1)) })
        }.value
    }
    private static var computerNames: [String] {
        let name = SCDynamicStoreCopyComputerName(nil, nil) as String?, host = SCDynamicStoreCopyLocalHostName(nil) as String?
        return [name, host].compactMap { $0 }
    }
    static func pack(_ report: FeedbackReport) async -> URL? {
        let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.dateFormat = "yyyyMMdd-HHmm"
        let name = "QuotaClock-feedback-" + formatter.string(from: .now)
        return await Task.detached(priority: .userInitiated) {
            // Gone with the other temporary files, so nothing piles up.
            try? report.pack(as: name, in: FileManager.default.temporaryDirectory.appendingPathComponent("QuotaClock Feedback", isDirectory: true))
        }.value
    }
    /// The log of the app, its widgets and its screen saver. Only administrators may read all of it; others get what this run of the app wrote.
    nonisolated private static func log() -> String {
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        process.arguments = ["show", "--last", "1d", "--style", "compact", "--predicate", "subsystem == \"com.quotaclock\""]
        process.standardOutput = output; process.standardError = FileHandle.nullDevice
        if (try? process.run()) != nil {
            let limit = DispatchWorkItem { if process.isRunning { process.terminate() } }
            DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: limit)
            let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit(); limit.cancel()
            let lines = FeedbackReport.log(text)
            if !lines.isEmpty { return lines }
        }
        guard let store = try? OSLogStore(scope: .currentProcessIdentifier), let entries = try? store.getEntries(matching: NSPredicate(format: "subsystem == %@", "com.quotaclock")) else { return "" }
        return FeedbackReport.log(entries.compactMap { $0 as? OSLogEntryLog }.map { "\($0.date.ISO8601Format()) \($0.process) [\($0.subsystem):\($0.category)] \($0.composedMessage)" }.joined(separator: "\n"))
    }
    /// The three latest crash reports of the last thirty days.
    nonisolated private static func crashes() -> [String] {
        let folders = [FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports"), URL(fileURLWithPath: "/Library/Logs/DiagnosticReports")]
        let files = folders.flatMap { (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] }
        return files.filter { $0.lastPathComponent.hasPrefix("Quota") && ["ips", "crash", "diag", "hang", "spin"].contains($0.pathExtension) }
            .compactMap { file in (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate).map { (file, $0) } }
            .filter { $0.1 > Date().addingTimeInterval(-30 * 86_400) }.sorted { $0.1 > $1.1 }.prefix(3)
            .compactMap { try? String(decoding: Data(contentsOf: $0.0).prefix(400_000), as: UTF8.self) }
    }
}
