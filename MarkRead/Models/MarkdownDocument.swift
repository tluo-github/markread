import Combine
import Foundation

final class MarkdownDocumentState: ObservableObject {
    @Published var fileURL: URL?
    @Published var content: String = ""
    @Published var title: String = "MarkRead"
    @Published var headings: [TOCItem] = []
    @Published var activeHeadingID: String?
    @Published var wordCount: Int = 0
    @Published var readingMinutes: Int = 1
    @Published var errorMessage: String?
    @Published var isSample: Bool = false
    /// A new document from File > New that has not been saved to disk yet.
    @Published var isUntitled: Bool = false
    /// The text has edits that are not saved to `fileURL` yet.
    @Published var isDirty: Bool = false
    @Published var renderVersion: UUID = UUID()
    var preserveScrollOnNextRender: Bool = false

    private var fileWatcher: FileWatcher?
    private var pendingPreviewRender: DispatchWorkItem?

    var hasDocument: Bool {
        fileURL != nil || isSample || isUntitled
    }

    /// Files and new documents can be edited; the bundled showcase cannot.
    var isEditable: Bool {
        fileURL != nil || isUntitled
    }

    var baseDirectoryURL: URL? {
        fileURL?.deletingLastPathComponent()
    }

    func load(url: URL, preserveScroll: Bool = false) {
        let standardized = url.standardizedFileURL
        pendingPreviewRender?.cancel()
        do {
            let text = try String(contentsOf: standardized, encoding: .utf8)
            self.fileURL = standardized
            self.isSample = false
            self.isUntitled = false
            self.isDirty = false
            self.content = text
            self.title = standardized.lastPathComponent
            self.errorMessage = nil
            self.preserveScrollOnNextRender = preserveScroll
            self.updateStats(from: text)
            self.renderVersion = UUID()
            self.watchFile(standardized)
        } catch {
            self.errorMessage = "Unable to open \(standardized.lastPathComponent): \(error.localizedDescription)"
        }
    }

    func loadSample() {
        stopWatching()
        if let sampleURL = Bundle.main.url(forResource: "Sample", withExtension: "md"),
           let text = try? String(contentsOf: sampleURL, encoding: .utf8) {
            self.fileURL = nil
            self.isSample = true
            self.isUntitled = false
            self.isDirty = false
            self.content = text
            self.title = "Sample.md"
            self.errorMessage = nil
            self.preserveScrollOnNextRender = false
            self.updateStats(from: text)
            self.renderVersion = UUID()
        }
    }

    func newUntitled(title: String) {
        stopWatching()
        pendingPreviewRender?.cancel()
        fileURL = nil
        isSample = false
        isUntitled = true
        isDirty = false
        content = ""
        self.title = title
        errorMessage = nil
        preserveScrollOnNextRender = false
        updateStats(from: "")
        renderVersion = UUID()
    }

    /// Text typed in the editor. The preview re-renders shortly after typing pauses.
    func edit(_ text: String) {
        guard text != content else { return }
        content = text
        isDirty = true
        pendingPreviewRender?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.updateStats(from: self.content)
            self.preserveScrollOnNextRender = true
            self.renderVersion = UUID()
        }
        pendingPreviewRender = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    func save(to url: URL) throws {
        let standardized = url.standardizedFileURL
        try content.write(to: standardized, atomically: true, encoding: .utf8)
        fileURL = standardized
        isUntitled = false
        isSample = false
        isDirty = false
        title = standardized.lastPathComponent
        watchFile(standardized)
    }

    /// Called by the file watcher. Our own saves and changes to a document with unsaved
    /// edits leave the text alone, so typing is never replaced by what is on disk.
    private func reloadAfterExternalChange() {
        guard let url = fileURL, !isDirty,
              let text = try? String(contentsOf: url, encoding: .utf8),
              text != content
        else { return }
        load(url: url, preserveScroll: true)
    }

    func reload(preserveScroll: Bool = true) {
        guard let url = fileURL else { return }
        load(url: url, preserveScroll: preserveScroll)
    }

    func openRelativeMarkdown(path: String) {
        guard let baseDir = baseDirectoryURL else { return }
        let targetURL = URL(fileURLWithPath: path, relativeTo: baseDir).standardizedFileURL
        guard FileManager.default.fileExists(atPath: targetURL.path) else { return }
        if isDirty {
            // Keep unsaved edits: follow the link in another window.
            AppRouter.shared.enqueueExternalURLs([targetURL])
        } else {
            load(url: targetURL, preserveScroll: false)
        }
    }

    func stopWatching() {
        fileWatcher?.stop()
        fileWatcher = nil
    }

    private func watchFile(_ url: URL) {
        fileWatcher?.stop()
        let watcher = FileWatcher(url: url) { [weak self] in
            DispatchQueue.main.async {
                self?.reloadAfterExternalChange()
            }
        }
        watcher.start()
        self.fileWatcher = watcher
    }

    private func updateStats(from text: String) {
        // Count CJK characters + whitespace-delimited words
        var cjkCount = 0
        var nonCJKBuffer = ""
        for scalar in text.unicodeScalars {
            if (0x4E00...0x9FFF).contains(scalar.value) || (0x3400...0x4DBF).contains(scalar.value) {
                cjkCount += 1
            } else {
                nonCJKBuffer.unicodeScalars.append(scalar)
            }
        }
        let latinWords = nonCJKBuffer.split { $0.isWhitespace || $0.isNewline }.count
        let total = cjkCount + latinWords
        self.wordCount = total
        self.readingMinutes = max(1, Int(ceil(Double(total) / 240.0)))
    }

    deinit {
        fileWatcher?.stop()
    }
}
