import SwiftUI
import SwiftData

/// Horizontal tab bar rendered above the editor area.
struct TabBarView: View {
    @Environment(\.modelContext) private var modelContext
    var tabManager: TabManager

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(tabManager.tabs) { tab in
                    TabItemView(
                        tab: tab,
                        isActive: tab.id == tabManager.activeTabId,
                        title: noteTitle(for: tab.noteId),
                        onSelect: { tabManager.activeTabId = tab.id },
                        onClose: { tabManager.closeTab(id: tab.id) },
                        onCloseOthers: { tabManager.closeOtherTabs(except: tab.id) },
                        onCloseAll: { tabManager.closeAllTabs() }
                    )

                    if tab.id != tabManager.tabs.last?.id {
                        Divider()
                            .frame(height: 16)
                            .opacity(0.3)
                    }
                }
            }
            .padding(.horizontal, 8)
        }
        .frame(height: 34)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private func noteTitle(for noteId: UUID) -> String {
        let descriptor = FetchDescriptor<Note>(predicate: #Predicate { $0.id == noteId })
        if let note = try? modelContext.fetch(descriptor).first {
            return note.title.isEmpty ? "Untitled" : note.title
        }
        return "Untitled"
    }
}

struct TabItemView: View {
    let tab: TabManager.TabItem
    let isActive: Bool
    let title: String
    let onSelect: () -> Void
    let onClose: () -> Void
    let onCloseOthers: () -> Void
    let onCloseAll: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: isActive ? .semibold : .regular, design: .rounded))
                .foregroundStyle(isActive ? .primary : .secondary)
                .lineLimit(1)
                .frame(maxWidth: 160)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 14, height: 14)
                    .background(
                        Circle()
                            .fill(Color.primary.opacity(isHovered ? 0.1 : 0))
                    )
            }
            .buttonStyle(.plain)
            .opacity(isHovered || isActive ? 1 : 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isActive ? Color.primary.opacity(0.08) : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture { onSelect() }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.1)) { isHovered = hovering }
        }
        .contextMenu {
            Button("Close Tab") { onClose() }
            Button("Close Other Tabs") { onCloseOthers() }
            Button("Close All Tabs") { onCloseAll() }
        }
        .draggable(tab.id.uuidString)
    }
}
