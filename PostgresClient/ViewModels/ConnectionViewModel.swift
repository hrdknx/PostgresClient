import Foundation

@MainActor
class ConnectionViewModel: ObservableObject {
    @Published var connections: [ConnectionConfig] = []
    @Published var currentConnection: ConnectionConfig?
    @Published var isConnected = false
    @Published var isConnecting = false
    @Published var errorMessage: String?

    private let connectionStore: ConnectionStore
    private let postgresService: PostgresService

    init(connectionStore: ConnectionStore, postgresService: PostgresService) {
        self.connectionStore = connectionStore
        self.postgresService = postgresService
        self.connections = connectionStore.connections
    }

    func connect(to config: ConnectionConfig, password: String) async {
        isConnecting = true
        errorMessage = nil

        do {
            try await postgresService.connect(config: config, password: password)
            currentConnection = config
            isConnected = true
        } catch {
            errorMessage = error.localizedDescription
            isConnected = false
        }

        isConnecting = false
    }

    func disconnect() async {
        await postgresService.disconnect()
        isConnected = false
        currentConnection = nil
    }

    func saveConnection(_ config: ConnectionConfig, password: String) async throws {
        try await connectionStore.add(config, password: password)
        connections = connectionStore.connections
    }

    func deleteConnection(_ config: ConnectionConfig) async throws {
        try await connectionStore.delete(config)
        connections = connectionStore.connections
    }
}
