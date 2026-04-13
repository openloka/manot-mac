import SwiftUI

/// Manages the set of open note tabs and tracks which tab is active.
@MainActor
@Observable
final class TabManager {

    struct TabItem: Identifiable, Equatable {
        let id: UUID          // tab's own identity
        let noteId: UUID      // the note this tab displays
        var editorMode: String // persisted editor mode per tab ("edit", "split", "preview")

        init(noteId: UUID, editorMode: String = "edit") {
            self.id = UUID()
            self.noteId = noteId
            self.editorMode = editorMode
        }
    }

    var tabs: [TabItem] = []
    var activeTabId: UUID?

    /// The note ID of the currently active tab, if any.
    var activeNoteId: UUID? {
        guard let activeTabId else { return nil }
        return tabs.first { $0.id == activeTabId }?.noteId
    }

    // MARK: - Actions

    /// Open a note. If already open, switch to its tab. Otherwise create a new tab.
    func openNote(id noteId: UUID) {
        if let existing = tabs.first(where: { $0.noteId == noteId }) {
            activeTabId = existing.id
        } else {
            let tab = TabItem(noteId: noteId)
            tabs.append(tab)
            activeTabId = tab.id
        }
    }

    /// Close a specific tab by its tab ID.
    func closeTab(id tabId: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == tabId }) else { return }
        let wasActive = activeTabId == tabId
        tabs.remove(at: index)

        if wasActive {
            if tabs.isEmpty {
                activeTabId = nil
            } else {
                // Activate the nearest tab (prefer the one at the same index, or the last)
                let newIndex = min(index, tabs.count - 1)
                activeTabId = tabs[newIndex].id
            }
        }
    }

    /// Close the currently active tab.
    func closeActiveTab() {
        guard let activeTabId else { return }
        closeTab(id: activeTabId)
    }

    /// Close all tabs except the given one.
    func closeOtherTabs(except tabId: UUID) {
        tabs.removeAll { $0.id != tabId }
        activeTabId = tabId
    }

    /// Close all tabs.
    func closeAllTabs() {
        tabs.removeAll()
        activeTabId = nil
    }

    /// Close any tab displaying the given note (e.g. when the note is deleted).
    func closeTabsForNote(id noteId: UUID) {
        let tabIds = tabs.filter { $0.noteId == noteId }.map(\.id)
        for tabId in tabIds {
            closeTab(id: tabId)
        }
    }

    /// Switch to the next tab. Wraps around.
    func selectNextTab() {
        guard tabs.count > 1, let activeTabId,
              let index = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        let next = (index + 1) % tabs.count
        self.activeTabId = tabs[next].id
    }

    /// Switch to the previous tab. Wraps around.
    func selectPreviousTab() {
        guard tabs.count > 1, let activeTabId,
              let index = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        let prev = (index - 1 + tabs.count) % tabs.count
        self.activeTabId = tabs[prev].id
    }

    /// Move a tab from one index to another (for drag-reorder).
    func moveTab(from source: IndexSet, to destination: Int) {
        tabs.move(fromOffsets: source, toOffset: destination)
    }

    /// Update the editor mode for the active tab.
    func setEditorMode(_ mode: String) {
        guard let activeTabId,
              let index = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        tabs[index].editorMode = mode
    }

    /// Get the editor mode for the active tab.
    var activeEditorMode: String {
        guard let activeTabId else { return "edit" }
        return tabs.first { $0.id == activeTabId }?.editorMode ?? "edit"
    }
}
