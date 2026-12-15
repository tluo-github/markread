import AppKit

/// Lets a reader window refuse to close (to ask about unsaved edits). SwiftUI owns the
/// window's delegate, so this sits in front of it and forwards every other message.
final class WindowCloseGuard: NSObject, NSWindowDelegate {
    weak var original: NSWindowDelegate?
    /// Return false to keep the window open.
    var shouldClose: ((NSWindow) -> Bool)?

    func install(on window: NSWindow) {
        guard window.delegate !== self else { return }
        original = window.delegate
        window.delegate = self
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let original, original.responds(to: aSelector) {
            return original
        }
        return super.forwardingTarget(for: aSelector)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if let shouldClose, !shouldClose(sender) {
            return false
        }
        return original?.windowShouldClose?(sender) ?? true
    }
}
