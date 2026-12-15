import Foundation
import JavaScriptCore
import Quartz
import UniformTypeIdentifiers

final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    private static let rendererQueue = DispatchQueue(label: "com.zhiyue.quicklook.js")
    private static var cachedContext: JSContext?
    private static var cachedCSS: String = ""

    private static let maxTotalAttachmentBytes = 32 * 1024 * 1024
    private static let imgSrcRegex = try! NSRegularExpression(
        pattern: #"(<img\b[^>]*?\bsrc=)(["'])([^"']+)\2"#,
        options: [.caseInsensitive]
    )

    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let fileURL = request.fileURL
        let markdown = try readMarkdownText(from: fileURL)
        let title = fileURL.lastPathComponent
        let rawHTML = Self.renderHTML(markdown: markdown, title: title)
        let baseDir = fileURL.deletingLastPathComponent()
        let (html, attachments) = Self.inlineLocalImages(in: rawHTML, baseDirectory: baseDir)

        let data = Data(html.utf8)
        let reply = QLPreviewReply(
            dataOfContentType: .html,
            contentSize: CGSize(width: 880, height: 680)
        ) { replyToUpdate in
            replyToUpdate.attachments = attachments
            return data
        }
        reply.stringEncoding = .utf8
        reply.title = title
        return reply
    }

    /// 把 HTML 中引用的本地图片转为 cid: 附件，确保 Quick Look 预览能正确显示相对/绝对路径图片。
    private static func inlineLocalImages(
        in html: String,
        baseDirectory: URL
    ) -> (String, [String: QLPreviewReplyAttachment]) {
        let nsHTML = html as NSString
        let matches = imgSrcRegex.matches(
            in: html,
            options: [],
            range: NSRange(location: 0, length: nsHTML.length)
        )
        guard !matches.isEmpty else { return (html, [:]) }

        var attachments: [String: QLPreviewReplyAttachment] = [:]
        var pathToCID: [String: String] = [:]
        var totalBytes = 0

        let result = NSMutableString(string: html)
        // 逆序替换，避免 range 偏移
        for match in matches.reversed() {
            let srcRange = match.range(at: 3)
            let rawSrc = nsHTML.substring(with: srcRange)
            guard let imageURL = resolveLocalImageURL(rawSrc, baseDirectory: baseDirectory) else {
                continue
            }

            let cacheKey = imageURL.path
            if let existingCID = pathToCID[cacheKey] {
                result.replaceCharacters(in: srcRange, with: "cid:\(existingCID)")
                continue
            }

            guard let imageData = try? Data(contentsOf: imageURL),
                  !imageData.isEmpty,
                  totalBytes + imageData.count <= maxTotalAttachmentBytes else {
                continue
            }

            let cid = "img-\(attachments.count)"
            let contentType = contentTypeForURL(imageURL)
            attachments[cid] = QLPreviewReplyAttachment(data: imageData, contentType: contentType)
            pathToCID[cacheKey] = cid
            totalBytes += imageData.count
            result.replaceCharacters(in: srcRange, with: "cid:\(cid)")
        }

        return (result as String, attachments)
    }

    private static func resolveLocalImageURL(_ rawSrc: String, baseDirectory: URL) -> URL? {
        let unescaped = rawSrc
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !unescaped.isEmpty else { return nil }

        let lower = unescaped.lowercased()
        if lower.hasPrefix("http://")
            || lower.hasPrefix("https://")
            || lower.hasPrefix("data:")
            || lower.hasPrefix("cid:")
            || lower.hasPrefix("//") {
            return nil
        }

        if lower.hasPrefix("file://") {
            guard let url = URL(string: unescaped), url.isFileURL else { return nil }
            let standardized = url.standardizedFileURL
            return FileManager.default.fileExists(atPath: standardized.path) ? standardized : nil
        }

        // 去掉查询参数或锚点
        let stripped = unescaped
            .split(separator: "#", maxSplits: 1).first.map(String.init)?
            .split(separator: "?", maxSplits: 1).first.map(String.init) ?? unescaped
        guard !stripped.isEmpty else { return nil }

        var candidates: [String] = []
        if let decoded = stripped.removingPercentEncoding, decoded != stripped {
            candidates.append(decoded)
        }
        candidates.append(stripped)

        for candidate in candidates {
            let url: URL
            if candidate.hasPrefix("/") {
                url = URL(fileURLWithPath: candidate).standardizedFileURL
            } else {
                url = URL(fileURLWithPath: candidate, relativeTo: baseDirectory).standardizedFileURL
            }
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    private static func contentTypeForURL(_ url: URL) -> UTType {
        switch url.pathExtension.lowercased() {
        case "png": return .png
        case "jpg", "jpeg": return .jpeg
        case "gif": return .gif
        case "webp": return .webP
        case "svg": return .svg
        case "heic": return .heic
        case "bmp": return .bmp
        case "tif", "tiff": return .tiff
        case "ico": return .ico
        default:
            return UTType(filenameExtension: url.pathExtension) ?? .data
        }
    }

    private func readMarkdownText(from url: URL) throws -> String {
        if let utf8 = try? String(contentsOf: url, encoding: .utf8) {
            return utf8
        }
        var detectedEncoding: String.Encoding = .utf8
        return try String(contentsOf: url, usedEncoding: &detectedEncoding)
    }

    private static func renderHTML(markdown: String, title: String) -> String {
        rendererQueue.sync {
            let context = makeOrGetContext()
            guard let fn = context.objectForKeyedSubscript("renderQuickLookHTML"),
                  let result = fn.call(withArguments: [markdown, cachedCSS, title, false]),
                  !result.isUndefined,
                  !result.isNull,
                  let html = result.toString() else {
                return fallbackHTML(markdown: markdown, title: title)
            }
            return html
        }
    }

    private static func makeOrGetContext() -> JSContext {
        if let existing = cachedContext {
            return existing
        }

        let ctx = JSContext()!
        ctx.evaluateScript("var window = this; var self = this;")

        let bundle = Bundle(for: PreviewProvider.self)
        if let webDir = bundle.resourceURL?.appendingPathComponent("web", isDirectory: true) {
            let vendorDir = webDir.appendingPathComponent("vendor", isDirectory: true)
            if let css = try? String(contentsOf: webDir.appendingPathComponent("themes.css"), encoding: .utf8) {
                cachedCSS = css
            }
            if let mdJS = try? String(contentsOf: vendorDir.appendingPathComponent("markdown-it.min.js"), encoding: .utf8) {
                ctx.evaluateScript(mdJS)
            }
            if let hlJS = try? String(contentsOf: vendorDir.appendingPathComponent("highlight.min.js"), encoding: .utf8) {
                ctx.evaluateScript(hlJS)
            }
            if let qlJS = try? String(contentsOf: webDir.appendingPathComponent("quicklook-render.js"), encoding: .utf8) {
                ctx.evaluateScript(qlJS)
            }
        }

        cachedContext = ctx
        return ctx
    }

    private static func fallbackHTML(markdown: String, title: String) -> String {
        let escaped = markdown
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return """
        <!DOCTYPE html>
        <html><head><meta charset="utf-8"><title>\(title)</title></head>
        <body style="font-family: -apple-system, sans-serif; padding: 24px;"><pre style="white-space: pre-wrap;">\(escaped)</pre></body></html>
        """
    }
}
