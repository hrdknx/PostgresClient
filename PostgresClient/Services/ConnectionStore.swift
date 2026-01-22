import Foundation

@MainActor
class ConnectionStore: ObservableObject {
    @Published private(set) var connections: [ConnectionConfig] = []

    private let keychainService = KeychainService()
    private let fileURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appFolder = appSupport.appendingPathComponent("PostgresClient", isDirectory: true)

        try? FileManager.default.createDirectory(at: appFolder, withIntermediateDirectories: true)

        fileURL = appFolder.appendingPathComponent("connections.json")
        loadConnections()
    }

    private func loadConnections() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            connections = []
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            connections = try JSONDecoder().decode([ConnectionConfig].self, from: data)
        } catch {
            print("Failed to load connections: \(error)")
            connections = []
        }
    }

    private func saveConnections() {
        do {
            let data = try JSONEncoder().encode(connections)
            try data.write(to: fileURL)
        } catch {
            print("Failed to save connections: \(error)")
        }
    }

    func add(_ connection: ConnectionConfig, password: String) async throws {
        try await keychainService.savePassword(password, for: connection.id)
        connections.append(connection)
        saveConnections()
    }

    func update(_ connection: ConnectionConfig, password: String?) async throws {
        if let password = password {
            try await keychainService.savePassword(password, for: connection.id)
        }

        if let index = connections.firstIndex(where: { $0.id == connection.id }) {
            connections[index] = connection
            saveConnections()
        }
    }

    func delete(_ connection: ConnectionConfig) async throws {
        try await keychainService.deletePassword(for: connection.id)
        connections.removeAll { $0.id == connection.id }
        saveConnections()
    }

    func getPassword(for connection: ConnectionConfig) async throws -> String {
        try await keychainService.getPassword(for: connection.id)
    }

    func duplicate(_ connection: ConnectionConfig) async throws {
        var newConnection = connection
        newConnection.id = UUID()
        newConnection.name = "\(connection.name) (Copy)"

        let password = try await keychainService.getPassword(for: connection.id)
        try await add(newConnection, password: password)
    }
}
