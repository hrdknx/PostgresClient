import SwiftUI

struct ConnectionFormView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var config = ConnectionConfig()
    @State private var password = ""
    @State private var saveConnection = true
    @State private var isConnecting = false
    @State private var errorMessage: String?

    var editingConnection: ConnectionConfig?

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Connection Details") {
                    TextField("Name (optional)", text: $config.name)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        TextField("Host", text: $config.host)
                            .textFieldStyle(.roundedBorder)

                        TextField("Port", value: $config.port, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                    }

                    TextField("Database", text: $config.database)
                        .textFieldStyle(.roundedBorder)
                }

                Section("Authentication") {
                    TextField("Username", text: $config.username)
                        .textFieldStyle(.roundedBorder)

                    SecureField("Password", text: $password)
                        .textFieldStyle(.roundedBorder)
                }

                Section("Options") {
                    Picker("SSL Mode", selection: $config.sslMode) {
                        ForEach(ConnectionConfig.SSLMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue.capitalized).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Save connection", isOn: $saveConnection)
                }

                if let error = errorMessage {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }
            .formStyle(.grouped)
            .padding()

            Divider()

            HStack {
                if !appState.connectionStore.connections.isEmpty {
                    Menu("Recent Connections") {
                        ForEach(appState.connectionStore.connections) { conn in
                            Button(conn.displayName) {
                                loadConnection(conn)
                            }
                        }
                    }
                }

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Connect") {
                    connect()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isConnecting || config.host.isEmpty || config.database.isEmpty || config.username.isEmpty)
            }
            .padding()
        }
        .frame(width: 450, height: 420)
        .onAppear {
            if let editing = editingConnection {
                config = editing
                loadSavedPassword(for: editing)
            }
        }
    }

    private func loadConnection(_ connection: ConnectionConfig) {
        config = connection
        loadSavedPassword(for: connection)
    }

    private func loadSavedPassword(for connection: ConnectionConfig) {
        Task {
            if let savedPassword = try? await appState.connectionStore.getPassword(for: connection) {
                password = savedPassword
            }
        }
    }

    private func connect() {
        isConnecting = true
        errorMessage = nil

        Task {
            do {
                try await appState.postgresService.connect(config: config, password: password)

                if saveConnection {
                    try await appState.connectionStore.add(config, password: password)
                }

                await MainActor.run {
                    appState.currentConnection = config
                    appState.isConnected = true
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isConnecting = false
                }
            }
        }
    }
}
