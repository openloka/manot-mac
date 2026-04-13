import SwiftUI
import CoreData
import Combine

enum SyncStatus: Equatable {
    case idle
    case syncing
    case succeeded
    case error(String)

    var iconName: String {
        switch self {
        case .idle:      return "icloud"
        case .syncing:   return "arrow.triangle.2.circlepath.icloud"
        case .succeeded: return "checkmark.icloud"
        case .error:     return "exclamationmark.icloud"
        }
    }

    var label: String {
        switch self {
        case .idle:           return "iCloud"
        case .syncing:        return "Syncing…"
        case .succeeded:      return "Synced to iCloud"
        case .error(let msg): return "Sync error: \(msg)"
        }
    }

    var color: Color {
        switch self {
        case .idle:      return .secondary
        case .syncing:   return .blue
        case .succeeded: return .secondary
        case .error:     return .orange
        }
    }
}

@MainActor
final class SyncMonitor: ObservableObject {
    @Published var status: SyncStatus = .idle

    private var cancellable: AnyCancellable?

    init() {
        cancellable = NotificationCenter.default
            .publisher(for: NSPersistentCloudKitContainer.eventChangedNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                self?.handleEvent(notification)
            }
    }

    private func handleEvent(_ notification: Notification) {
        guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                as? NSPersistentCloudKitContainer.Event else { return }

        if event.endDate == nil {
            status = .syncing
        } else if event.succeeded {
            status = .succeeded
        } else if let error = event.error {
            status = .error(error.localizedDescription)
        } else {
            status = .idle
        }
    }
}
