import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var themeManager: ThemeManager

    @Query(filter: #Predicate<Folder> { $0.parentFolder == nil }, sort: \.sortOrder)
    private var rootFolders: [Folder]

    @Query(filter: #Predicate<Note> { $0.folder == nil }, sort: \.updatedAt, order: .reverse)
    private var unfolderedNotes: [Note]

    @Query private var allNotes: [Note]

    @State private var tabManager = TabManager()
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    @State private var isZenMode = false
    @State private var searchText = ""

    /// The note currently shown by the sidebar selection highlight.
    /// Kept in sync with the active tab.
    private var selectedNoteId: UUID? {
        tabManager.activeNoteId
    }

    /// Resolve the active Note object from the active tab's noteId.
    private var activeNote: Note? {
        guard let noteId = tabManager.activeNoteId else { return nil }
        return allNotes.first { $0.id == noteId }
    }

    /// Binding used by SidebarView – opening a note goes through TabManager.
    private var selectedNoteBinding: Binding<Note?> {
        Binding(
            get: { activeNote },
            set: { newNote in
                if let note = newNote {
                    tabManager.openNote(id: note.id)
                }
            }
        )
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView(
                selectedNote: selectedNoteBinding,
                searchText: $searchText,
                tabManager: tabManager
            )
            .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
        } detail: {
            VStack(spacing: 0) {
                if tabManager.tabs.count > 1 {
                    TabBarView(tabManager: tabManager)
                }

                if let note = activeNote {
                    EditorView(note: note, isZenMode: $isZenMode)
                        .id(note.id)
                } else {
                    EmptyStateView()
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar(isZenMode ? .hidden : .visible, for: .windowToolbar)
        .onAppear {
            themeManager.applyToNSApp()
            if tabManager.tabs.isEmpty {
                let allNotesSorted = rootFolders.flatMap { $0.sortedNotes } + Array(unfolderedNotes)
                if let mostRecent = allNotesSorted.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
                    tabManager.openNote(id: mostRecent.id)
                }
            }
        }
        .onChange(of: isZenMode) { _, isZen in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                columnVisibility = isZen ? .detailOnly : .all
            }
        }
        // Tab keyboard shortcuts via NotificationCenter
        .onReceive(NotificationCenter.default.publisher(for: .closeTab)) { _ in
            tabManager.closeActiveTab()
        }
        .onReceive(NotificationCenter.default.publisher(for: .nextTab)) { _ in
            tabManager.selectNextTab()
        }
        .onReceive(NotificationCenter.default.publisher(for: .previousTab)) { _ in
            tabManager.selectPreviousTab()
        }
    }
}
