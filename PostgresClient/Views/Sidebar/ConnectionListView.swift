import SwiftUI

struct ConnectionListView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedConnection: ConnectionConfig?
    @State private var showDeleteConfirm = false
    @State private var connectionToDelete: ConnectionConfig?

    var body: some View {
        List(selection: $selectedConnection) {
            Section("Saved Connections") {
                ForEach(appState.connectionStore.connections) { connection in
                    ConnectionRowView(connection: connection)
                        .tag(connection)
                        .contextMenu {
                            Button("Connect") {
                                connectTo(connection)
                            }

                            Button("Duplicate") {
                                Task {
                                    try? await appState.connectionStore.duplicate(connection)
                                }
                            }

                            Divider()

                            Button("Delete", role: .destructive) {
                                connectionToDelete = connection
                                showDeleteConfirm = true
                            }
                        }
                }
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 200)
        .alert("Delete Connection", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                if let connection = connectionToDelete {
                    Task {
                        try? await appState.connectionStore.delete(connection)
                    }
                }
            }
        } message: {
            Text("Are you sure you want to delete this connection?")
        }
    }

    private func connectTo(_ connection: ConnectionConfig) {
        Task {
            do {
                let password = try await appState.connectionStore.getPassword(for: connection)
                try await appState.postgresService.connect(config: connection, password: password)
                await MainActor.run {
                    appState.currentConnection = connection
                    appState.isConnected = true
                }
            } catch {
                await MainActor.run {
                    appState.connectionError = error.localizedDescription
                }
            }
        }
    }
}

struct ConnectionRowView: View {
    let connection: ConnectionConfig

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(connection.displayName)
                .font(.body)

            Text("\(connection.host):\(connection.port)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
