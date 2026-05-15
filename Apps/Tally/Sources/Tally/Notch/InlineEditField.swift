import AppKit
import SwiftUI

/// A SwiftUI-wrapped NSTextField that auto-focuses on appear and positions
/// the cursor at the end of the existing text — so the user can keep typing
/// without reaching for the mouse. SwiftUI's native TextField on macOS
/// select-alls when programmatically focused, which isn't what we want for
/// "press E to append to the selected suggestion."
struct InlineEditField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    var onSubmit: () -> Void
    var onCancel: () -> Void

    func makeNSView(context: Context) -> AutoFocusTextField {
        let field = AutoFocusTextField()
        field.stringValue = text
        field.placeholderString = placeholder
        field.delegate = context.coordinator
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont.systemFont(ofSize: 12)
        field.textColor = NSColor(Palette.body)
        field.lineBreakMode = .byTruncatingTail
        return field
    }

    func updateNSView(_ field: AutoFocusTextField, context: Context) {
        if field.stringValue != text {
            field.stringValue = text
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: InlineEditField

        init(_ parent: InlineEditField) { self.parent = parent }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func control(
            _ control: NSControl,
            textView: NSTextView,
            doCommandBy commandSelector: Selector
        ) -> Bool {
            switch commandSelector {
            case #selector(NSResponder.insertNewline(_:)):
                parent.onSubmit()
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                parent.onCancel()
                return true
            default:
                return false
            }
        }
    }
}

/// NSTextField subclass that becomes first responder and moves the caret to
/// the end of its text on first mount in a window. Subclassing (rather than
/// scheduling focus from `updateNSView`) avoids races with SwiftUI's mount
/// timing — `viewDidMoveToWindow` is guaranteed to fire after the view is
/// inserted into the window hierarchy.
final class AutoFocusTextField: NSTextField {
    private var hasFocused = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard !hasFocused, let window = window else { return }
        hasFocused = true
        // Defer one runloop tick so the field is fully wired into the
        // responder chain before makeFirstResponder is called.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            window.makeFirstResponder(self)
            if let editor = self.currentEditor() {
                let end = self.stringValue.count
                editor.selectedRange = NSRange(location: end, length: 0)
            }
        }
    }
}
