import SwiftUI
import AppKit

/// A syntax-highlighted markdown editor backed by NSTextView.
/// Highlights: Headers (blue/bold), Bold (**), Italic (_), `code`, URLs
struct SyntaxTextEditor: NSViewRepresentable {
    @Binding var text: String
    var noteId: UUID?
    var onChange: () -> Void
    var scrollSyncManager: ScrollSyncManager?
    @Environment(\.colorScheme) private var colorScheme

    // MARK: - NSViewRepresentable

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = ImageDropTextView()
        textView.coordinator = context.coordinator

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true

        textView.autoresizingMask = [.width]
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.isVerticallyResizable = true

        context.coordinator.textView = textView
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = true
        textView.isContinuousSpellCheckingEnabled = true
        textView.font = NSFont.systemFont(ofSize: 14, weight: .regular)
        textView.textContainerInset = NSSize(width: 24, height: 24)
        textView.textContainer?.lineFragmentPadding = 0
        textView.string = text

        // Styling
        textView.backgroundColor = NSColor.textBackgroundColor
        scrollView.backgroundColor = NSColor.textBackgroundColor

        // Line wrapping
        textView.textContainer?.widthTracksTextView = true
        textView.isHorizontallyResizable = false

        // Register for image drag types
        textView.registerForDraggedTypes([.fileURL, .png, .tiff])

        applyHighlighting(to: textView)

        if let scrollSyncManager = scrollSyncManager {
            scrollSyncManager.editorScrollView = scrollView
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        if let scrollSyncManager = scrollSyncManager {
            scrollSyncManager.editorScrollView = scrollView
        }

        guard let textView = scrollView.documentView as? NSTextView else { return }
        guard let storage = textView.textStorage else { return }
        // Bail early if nothing changed — avoids any unnecessary work.
        guard storage.string != text else { return }

        // Using textView.string = … destroys scroll position because AppKit
        // treats it as a full document reload. Replacing via NSTextStorage is
        // an incremental edit that preserves layout, scroll, and selection.
        let fullRange = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.replaceCharacters(in: fullRange, with: text)
        storage.endEditing()

        applyHighlighting(to: textView)
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: SyntaxTextEditor
        weak var textView: NSTextView?
        private var highlightTask: Task<Void, Never>?

        private static let supportedImageExtensions: Set<String> = [
            "png", "jpg", "jpeg", "gif", "webp", "tiff", "bmp", "heic"
        ]

        init(_ parent: SyntaxTextEditor) {
            self.parent = parent
            super.init()
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleInsertMarkdown(_:)),
                name: NSNotification.Name("insertMarkdown"),
                object: nil
            )
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleJumpToRange(_:)),
                name: NSNotification.Name("jumpToRange"),
                object: nil
            )
        }

        deinit {
            NotificationCenter.default.removeObserver(self)
        }

        @MainActor
        @objc func handleInsertMarkdown(_ notification: Notification) {
            guard let textView = textView,
                  let window = textView.window,
                  window.isKeyWindow,
                  let userInfo = notification.userInfo,
                  let prefix = userInfo["prefix"] as? String,
                  let suffix = userInfo["suffix"] as? String else { return }
            
            // Force focus back to the text view if a toolbar button was clicked
            if window.firstResponder != textView {
                window.makeFirstResponder(textView)
            }
            
            let range = textView.selectedRange()
            let selectedText = (textView.string as NSString).substring(with: range)
            let replacementText = prefix + selectedText + suffix
            
            if textView.shouldChangeText(in: range, replacementString: replacementText) {
                textView.replaceCharacters(in: range, with: replacementText)
                textView.didChangeText()
                
                // Move cursor correctly
                if selectedText.isEmpty {
                    // Place cursor between prefix and suffix
                    let newPos = range.location + prefix.count
                    textView.setSelectedRange(NSRange(location: newPos, length: 0))
                } else {
                    // Select the wrapped text (keep internal selection)
                    let newRange = NSRange(location: range.location + prefix.count, length: selectedText.count)
                    textView.setSelectedRange(newRange)
                }
            }
        }

        @MainActor
        @objc func handleJumpToRange(_ notification: Notification) {
            guard let textView = textView,
                  let window = textView.window,
                  window.isKeyWindow,
                  let userInfo = notification.userInfo,
                  let range = userInfo["range"] as? NSRange else { return }
            
            textView.setSelectedRange(range)
            textView.scrollRangeToVisible(range)
            
            if window.firstResponder != textView {
                window.makeFirstResponder(textView)
            }
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            parent.onChange()

            // Debounce highlighting
            highlightTask?.cancel()
            highlightTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled else { return }
                self.parent.applyHighlighting(to: textView)
            }
        }

        // MARK: - Image Handling

        /// Handle pasted image data from clipboard.
        @MainActor
        func handlePasteImage() -> Bool {
            let pb = NSPasteboard.general

            // Try image data first (screenshots, copied images)
            if let imageData = pb.data(forType: .png) ?? pb.data(forType: .tiff) {
                let data: Data
                let ext: String
                if let pngData = pb.data(forType: .png) {
                    data = pngData
                    ext = "png"
                } else if let img = NSImage(data: imageData),
                          let tiffRep = img.tiffRepresentation,
                          let bitmapRep = NSBitmapImageRep(data: tiffRep),
                          let pngData = bitmapRep.representation(using: .png, properties: [:]) {
                    data = pngData
                    ext = "png"
                } else {
                    return false
                }
                return insertImageData(data, fileExtension: ext)
            }

            // Try file URLs (dragged image files)
            if let urls = pb.readObjects(forClasses: [NSURL.self]) as? [URL] {
                for url in urls {
                    if Self.supportedImageExtensions.contains(url.pathExtension.lowercased()) {
                        if insertImageFile(url) { return true }
                    }
                }
            }

            return false
        }

        /// Handle a dropped image file URL.
        @MainActor
        func handleDroppedFile(_ url: URL) -> Bool {
            guard Self.supportedImageExtensions.contains(url.pathExtension.lowercased()) else { return false }
            return insertImageFile(url)
        }

        @MainActor
        private func insertImageData(_ data: Data, fileExtension: String) -> Bool {
            guard let noteId = parent.noteId,
                  let path = ImageStorageManager.saveImage(data: data, noteId: noteId, fileExtension: fileExtension) else { return false }
            insertMarkdownImageAtCursor(path: path, alt: "image")
            return true
        }

        @MainActor
        private func insertImageFile(_ url: URL) -> Bool {
            guard let noteId = parent.noteId,
                  let path = ImageStorageManager.copyImage(from: url, noteId: noteId) else { return false }
            let alt = url.deletingPathExtension().lastPathComponent
            insertMarkdownImageAtCursor(path: path, alt: alt)
            return true
        }

        @MainActor
        private func insertMarkdownImageAtCursor(path: String, alt: String) {
            guard let textView = textView else { return }
            let markdown = "![" + alt + "](" + path + ")"
            let range = textView.selectedRange()

            if textView.shouldChangeText(in: range, replacementString: markdown) {
                textView.replaceCharacters(in: range, with: markdown)
                textView.didChangeText()
                let newPos = range.location + markdown.count
                textView.setSelectedRange(NSRange(location: newPos, length: 0))
            }
        }
    }

    // MARK: - Syntax Highlighting

    func applyHighlighting(to textView: NSTextView) {
        guard let storage = textView.textStorage else { return }
        let text = storage.string

        var highlighter = MarkdownHighlighter(storage: storage, text: text)
        highlighter.highlight()
    }
}

// MARK: - ImageDropTextView

/// Custom NSTextView subclass that intercepts paste and drag-drop operations
/// to handle image content.
final class ImageDropTextView: NSTextView {
    weak var coordinator: SyntaxTextEditor.Coordinator?

    override func paste(_ sender: Any?) {
        if let coordinator, coordinator.handlePasteImage() {
            return
        }
        super.paste(sender)
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        if hasImageFiles(sender) { return .copy }
        return super.draggingEntered(sender)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard let coordinator else { return super.performDragOperation(sender) }

        let pb = sender.draggingPasteboard
        if let urls = pb.readObjects(forClasses: [NSURL.self]) as? [URL] {
            for url in urls {
                if coordinator.handleDroppedFile(url) { return true }
            }
        }

        return super.performDragOperation(sender)
    }

    private func hasImageFiles(_ info: NSDraggingInfo) -> Bool {
        let pb = info.draggingPasteboard
        guard let urls = pb.readObjects(forClasses: [NSURL.self]) as? [URL] else { return false }
        let imageExts: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "tiff", "bmp", "heic"]
        return urls.contains { imageExts.contains($0.pathExtension.lowercased()) }
    }
}
