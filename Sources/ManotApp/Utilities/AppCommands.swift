import SwiftUI
import SwiftData

/// App-level menu commands (File menu additions)
struct AppCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .newItem) {
            Divider()
            Button("Export as Markdown…") {
                // Handled via EditorView toolbar
            }
            .keyboardShortcut("e", modifiers: [.command, .shift])
        }

        CommandGroup(after: .toolbar) {
            Button("Close Tab") {
                NotificationCenter.default.post(name: .closeTab, object: nil)
            }
            .keyboardShortcut("w", modifiers: .command)

            Divider()

            Button("Show Next Tab") {
                NotificationCenter.default.post(name: .nextTab, object: nil)
            }
            .keyboardShortcut("]", modifiers: [.command, .shift])

            Button("Show Previous Tab") {
                NotificationCenter.default.post(name: .previousTab, object: nil)
            }
            .keyboardShortcut("[", modifiers: [.command, .shift])
        }
    }
}

extension Notification.Name {
    static let closeTab = Notification.Name("closeTab")
    static let nextTab = Notification.Name("nextTab")
    static let previousTab = Notification.Name("previousTab")
}
