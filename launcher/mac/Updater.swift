// SPDX-License-Identifier: MIT
import AppKit
import CryptoKit
import SwiftUI

// The builder's updater, started by the player (Update in the banner, the Check for Updates alert): it downloads the release's zip, checks it against the release's SHA256SUMS.txt, unpacks it,
// checks that the app inside is a Bowshot of that version, and puts it next to this one. Nothing about this app changes until the new one is in place, so a failure leaves the player where they were,
// with a link to the release page. No password, no permission prompt: the folder must already be writable by the player (tested with an ad-hoc signed app in /Applications).
// The checksum comes from the same release as the zip, so it catches a damaged or cut download, not a release that was replaced on GitHub.
final class UpdaterModel: NSObject, ObservableObject, URLSessionDownloadDelegate {
    enum Phase: Equatable {
        case offer
        case downloading(Double)   // 0 to 1
        case checking              // the checksum, the unpacking and the checks on the app
        case ready(URL)            // the new Bowshot is in place
        case failed(String)        // what went wrong, in words for the player
    }
    @Published var phase: Phase = .offer
    let release: UpdateCheck.Release
    private var session: URLSession?
    private var work: URL?          // this update's own folder in the temporary directory, removed at the end
    private var expected = ""       // the zip's SHA-256 from the release's checksum file
    private var cancelled = false

    init(release: UpdateCheck.Release) { self.release = release; super.init() }

    private var installFolder: URL { Bundle.main.bundleURL.deletingLastPathComponent() }
    /// Why this copy cannot be replaced from here, nil when it can: a read-only folder, or the read-only copy macOS runs a downloaded app from before it is moved
    var blocker: String? {
        if Bundle.main.bundlePath.contains("/AppTranslocation/") { return "macOS is running this Bowshot from a temporary read-only copy. Move Bowshot to your Applications folder, open it from there, and update again." }
        if !FileManager.default.isWritableFile(atPath: installFolder.path) { return "Bowshot cannot write in \(installFolder.lastPathComponent), the folder this copy is in." }
        return nil
    }

    // MARK: Steps

    func start() {
        guard case .offer = phase else { return }
        guard let zip = release.zip, let sums = release.sums else { fail("This release has no zip or checksum file to install from."); return }
        if let blocker { fail(blocker); return }
        phase = .downloading(0)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: .main)
        self.session = session
        var request = URLRequest(url: sums); request.setValue("Bowshot", forHTTPHeaderField: "User-Agent")
        session.dataTask(with: request) { [weak self] data, response, _ in
            DispatchQueue.main.async {
                guard let self, !self.cancelled else { return }
                let line = ((response as? HTTPURLResponse)?.statusCode == 200 ? data.flatMap { String(data: $0, encoding: .utf8) } : nil)?
                    .split(separator: "\n").map { $0.split(whereSeparator: { $0 == " " || $0 == "*" }).map(String.init) }.first { $0.count == 2 && $0[1] == zip.lastPathComponent }
                guard let hash = line?[0].lowercased(), hash.count == 64 else { self.fail("The release's checksum file does not list this download."); return }
                self.expected = hash
                var zipRequest = URLRequest(url: zip); zipRequest.setValue("Bowshot", forHTTPHeaderField: "User-Agent")
                session.downloadTask(with: zipRequest).resume()
            }
        }.resume()
    }

    func cancel() {
        cancelled = true
        session?.invalidateAndCancel()
        cleanUp()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let total = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : (release.zipSize ?? 0)
        if total > 0, !cancelled { phase = .downloading(min(1, Double(totalBytesWritten) / Double(total))) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {   // the file is deleted when this returns: it is moved first
        guard !cancelled else { return }
        if (downloadTask.response as? HTTPURLResponse)?.statusCode != 200 { fail("GitHub did not send the download."); return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("bowshot-update-\(UUID().uuidString)")
        let zip = folder.appendingPathComponent("Bowshot.zip")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: location, to: zip)
        } catch { fail("The download could not be saved: \(error.localizedDescription)"); return }
        work = folder
        phase = .checking
        let expected = self.expected, version = release.version, destination = installFolder
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Self.install(zip: zip, in: folder, expected: expected, version: version, destination: destination)
            DispatchQueue.main.async {
                guard let self, !self.cancelled else { return }
                switch result {
                case .success(let app): self.cleanUp(); self.phase = .ready(app)
                case .failure(let problem): self.fail(problem.message)
                }
            }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, !cancelled, case .downloading = phase else { return }
        fail((error as? URLError)?.code == .notConnectedToInternet ? "You are offline." : "The download stopped: \(error.localizedDescription)")
    }

    struct Problem: Error { let message: String }

    /// The checks and the move, off the main thread. The app goes into the destination last, in one rename, so a failure before it changes nothing
    static func install(zip: URL, in folder: URL, expected: String, version: String, destination: URL) -> Result<URL, Problem> {
        let fm = FileManager.default
        guard let hash = sha256(of: zip), hash == expected else { return .failure(Problem(message: "The download does not match the release's checksum, so it was not installed.")) }
        let unpacked = folder.appendingPathComponent("unpacked")
        let ditto = Process(); ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto"); ditto.arguments = ["-x", "-k", zip.path, unpacked.path]
        do { try ditto.run(); ditto.waitUntilExit() } catch { return .failure(Problem(message: "The zip could not be opened.")) }
        guard ditto.terminationStatus == 0, let name = (try? fm.contentsOfDirectory(atPath: unpacked.path))?.first(where: { $0.hasSuffix(".app") }) else { return .failure(Problem(message: "The zip could not be opened.")) }
        let app = unpacked.appendingPathComponent(name)
        let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
        guard info?["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier, info?["BowshotVersion"] as? String == version else {
            return .failure(Problem(message: "The app in the zip is not Bowshot \(version), so it was not installed."))
        }
        let verify = Process(); verify.executableURL = URL(fileURLWithPath: "/usr/bin/codesign"); verify.arguments = ["--verify", "--deep", "--strict", app.path]
        verify.standardError = FileHandle.nullDevice
        do { try verify.run(); verify.waitUntilExit() } catch { return .failure(Problem(message: "The app could not be checked.")) }
        guard verify.terminationStatus == 0 else { return .failure(Problem(message: "The app in the zip is damaged, so it was not installed.")) }
        let target = destination.appendingPathComponent(name)
        guard !fm.fileExists(atPath: target.path) else { return .failure(Problem(message: "\(name) is already in \(destination.lastPathComponent). Open that one, or move it away and update again.")) }
        do { try fm.moveItem(at: app, to: target) } catch { return .failure(Problem(message: "The new Bowshot could not be put in \(destination.lastPathComponent): \(error.localizedDescription)")) }
        return .success(target)
    }

    static func sha256(of file: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try? handle.read(upToCount: 4 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func fail(_ message: String) {
        session?.invalidateAndCancel(); cleanUp()
        phase = .failed(message)
    }

    private func cleanUp() {
        if let work { try? FileManager.default.removeItem(at: work) }
        work = nil
    }

    /// Starts the new Bowshot (a second instance: it has the same bundle id as this one), then moves this old copy to the Trash and quits
    func openNew(_ app: URL, done: @escaping () -> Void) {
        let configuration = NSWorkspace.OpenConfiguration(); configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: app, configuration: configuration) { _, error in
            DispatchQueue.main.async {
                if let error { self.phase = .failed("The new Bowshot did not open: \(error.localizedDescription) It is in \(app.deletingLastPathComponent().lastPathComponent) if you want to open it yourself."); return }
                let old = Bundle.main.bundleURL
                if old.standardizedFileURL != app.standardizedFileURL { try? FileManager.default.trashItem(at: old, resultingItemURL: nil) }
                done()
            }
        }
    }
}

// MARK: - The window that goes with the update

struct UpdateSheet: View {
    @ObservedObject var u: UpdaterModel
    let busy: Bool          // a build or a setup step runs: Open waits, because this copy cannot quit
    let quit: () -> Void    // closes the sheet, then quits this copy
    let close: () -> Void

    private var step: Int {   // the step in progress, 0 to 3
        switch u.phase { case .offer: return -1; case .downloading: return 0; case .checking: return 1; case .ready: return 2; case .failed: return -1 }
    }
    private var sizeText: String { u.release.zipSize.map { " (about \(ByteCountFormatter.string(fromByteCount: $0, countStyle: .file)))" } ?? "" }
    private var steps: [String] { ["Download Bowshot \(u.release.version)", "Check it and put it next to this one", "Open the new Bowshot", "Build your game again"] }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: icon.name).font(.system(size: 34)).foregroundStyle(icon.color).frame(width: 40).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.headline)
                    Text(message).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            if case .failed = u.phase {} else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, text in
                        let done = i < step
                        HStack(spacing: 8) {
                            Image(systemName: done ? "checkmark.circle.fill" : (i == step ? "circle.inset.filled" : "circle")).foregroundStyle(done ? Color.green : (i == step ? Color.accentColor : Color.secondary))
                            Text(text).foregroundStyle(i <= step ? .primary : .secondary)
                        }
                        .font(.callout)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.leading, 54)
            }
            switch u.phase {
            case .downloading(let f): ProgressView(value: f).padding(.leading, 54)
            case .checking: ProgressView().progressViewStyle(.linear).padding(.leading, 54)
            default: EmptyView()
            }
            HStack {
                Spacer()
                buttons
            }
        }
        .padding(20)
        .frame(width: 480)
    }

    private var icon: (name: String, color: Color) {
        switch u.phase {
        case .offer, .downloading, .checking: return ("arrow.down.circle.fill", .accentColor)
        case .ready: return ("checkmark.circle.fill", .green)
        case .failed: return ("exclamationmark.triangle.fill", .orange)
        }
    }
    private var title: String {
        switch u.phase {
        case .offer: return "Update to Bowshot \(u.release.version)?"
        case .downloading: return "Downloading Bowshot \(u.release.version)"
        case .checking: return "Checking and installing"
        case .ready: return "Bowshot \(u.release.version) is installed"
        case .failed: return "The update did not install"
        }
    }
    private var message: String {
        switch u.phase {
        case .offer: return "Bowshot downloads the new version\(sizeText), checks it, and puts it next to this one. This copy stays until you open the new one. Your built game is not changed: after the update, build it again with the new Bowshot."
        case .downloading: return "Keep this window open. Cancelling changes nothing."
        case .checking: return "Checking the download against the release's checksum."
        case .ready(let app): return "It is in \(app.deletingLastPathComponent().lastPathComponent). Open it and build your game again: until you do, the game keeps the version it was built with. This copy goes to the Trash when the new one opens."
        case .failed(let why): return "\(why) Nothing was changed. The release page has the download."
        }
    }

    @ViewBuilder private var buttons: some View {
        switch u.phase {
        case .offer:
            Button("Cancel", action: close).keyboardShortcut(.cancelAction)
            Button("Update") { u.start() }.buttonStyle(.bsProminent).keyboardShortcut(.defaultAction)
        case .downloading, .checking:
            Button("Cancel") { u.cancel(); close() }.keyboardShortcut(.cancelAction)
        case .ready(let app):
            Button("Later", action: close).keyboardShortcut(.cancelAction)
            Button("Open Bowshot \(u.release.version)") { u.openNew(app, done: quit) }.buttonStyle(.bsProminent).keyboardShortcut(.defaultAction)
                .disabled(busy).help(busy ? "Wait for the running step to finish" : "")
        case .failed:
            Button("Close", action: close).keyboardShortcut(.cancelAction)
            Button("Open the Release Page") { NSWorkspace.shared.open(u.release.url); close() }.buttonStyle(.bsProminent).keyboardShortcut(.defaultAction)
        }
    }
}
