import AppKit
import SwiftUI

/// Plain-text Markdown editor. Smart quotes, dashes and other substitutions are off
/// so what is typed is exactly what ends up in the file.
struct MarkdownEditorView: NSViewRepresentable {
    let text: String
    let fontSize: CGFloat
    let backgroundColor: NSColor
    /// Becomes first responder when the view first appears (new documents).
    let focusOnAppear: Bool
    let onEdit: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onEdit: onEdit)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = true
        scrollView.backgroundColor = backgroundColor
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true

        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.drawsBackground = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.smartInsertDeleteEnabled = false
        textView.textContainerInset = NSSize(width: 18, height: 20)
        // Softer than the preview's text, so the source reads as the quieter pane.
        let textColor = NSColor.textColor.withAlphaComponent(0.78)
        textView.textColor = textColor
        textView.typingAttributes[.foregroundColor] = textColor
        textView.insertionPointColor = .textColor
        applyFont(to: textView)
        textView.string = text

        if focusOnAppear {
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
            }
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.onEdit = onEdit
        scrollView.backgroundColor = backgroundColor
        guard let textView = scrollView.documentView as? NSTextView else { return }
        applyFont(to: textView)
        // Only replace the text when it changed outside the editor (reload, open another
        // file), so the cursor and undo history survive ordinary typing.
        if textView.string != text, !textView.hasMarkedText() {
            let selection = textView.selectedRanges
            textView.string = text
            textView.textColor = textView.typingAttributes[.foregroundColor] as? NSColor
            let length = (text as NSString).length
            textView.selectedRanges = selection.map { value in
                let range = value.rangeValue
                let location = min(range.location, length)
                return NSValue(range: NSRange(location: location, length: min(range.length, length - location)))
            }
        }
    }

    private func applyFont(to textView: NSTextView) {
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        if textView.font != font {
            textView.font = font
            textView.typingAttributes[.font] = font
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var onEdit: (String) -> Void

        init(onEdit: @escaping (String) -> Void) {
            self.onEdit = onEdit
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            onEdit(textView.string)
        }
    }
}
