import SwiftUI

@main
struct PostgresClientApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(appState)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("New Connection") {
                    appState.showConnectionForm = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }
        }
    }
}

@MainActor
class AppState: ObservableObject {
    @Published var showConnectionForm = false
    @Published var currentConnection: ConnectionConfig?
    @Published var isConnected = false
    @Published var connectionError: String?

    let connectionStore = ConnectionStore()
    let postgresService = PostgresService()

    func connect(to config: ConnectionConfig) async {
        do {
            try await postgresService.connect(config: config)
            currentConnection = config
            isConnected = true
            connectionError = nil
        } catch {
            connectionError = error.localizedDescription
            isConnected = false
        }
    }

    func disconnect() async {
        await postgresService.disconnect()
        isConnected = false
        currentConnection = nil
    }
}
