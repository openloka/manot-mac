import SwiftUI
import SwiftData

@main
struct ManotApp: App {
    let modelContainer: ModelContainer
    @StateObject private var themeManager = ThemeManager()
    @StateObject private var syncMonitor = SyncMonitor()

    init() {
        do {
            let schema = Schema([Note.self, Folder.self])
            let config = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .automatic
            )
            modelContainer = try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup("Manot") {
            ContentView()
                .frame(minWidth: 780, minHeight: 520)
                .environmentObject(themeManager)
                .environmentObject(syncMonitor)
                .preferredColorScheme(themeManager.current.colorScheme)
        }
        .modelContainer(modelContainer)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            AppCommands()
        }
    }
}
