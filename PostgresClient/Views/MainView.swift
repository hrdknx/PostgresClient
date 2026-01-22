import SwiftUI

struct MainView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var browserViewModel = BrowserViewModel()
    @State private var selectedTable: TableInfo?
    @State private var showQueryEditor = false

    var body: some View {
        NavigationSplitView {
            SidebarView(viewModel: browserViewModel, selectedTable: $selectedTable)
        } detail: {
            if let table = selectedTable {
                TableDataView(table: table, postgresService: appState.postgresService)
            } else if showQueryEditor {
                QueryEditorView(postgresService: appState.postgresService)
            } else {
                ContentUnavailableView(
                    "No Selection",
                    systemImage: "table",
                    description: Text("Select a table from the sidebar or open the query editor")
                )
            }
        }
        .navigationTitle(appState.currentConnection?.displayName ?? "PostgreSQL Client")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showQueryEditor.toggle()
                    if showQueryEditor {
                        selectedTable = nil
                    }
                } label: {
                    Label("Query Editor", systemImage: "terminal")
                }
                .help("Toggle Query Editor")

                ConnectionStatusView()
            }
        }
        .sheet(isPresented: $appState.showConnectionForm) {
            ConnectionFormView()
        }
        .onAppear {
            browserViewModel.postgresService = appState.postgresService
        }
        .onChange(of: appState.isConnected) { _, isConnected in
            if isConnected {
                Task {
                    await browserViewModel.loadSchema()
                }
            } else {
                browserViewModel.clear()
                selectedTable = nil
            }
        }
    }
}

struct ConnectionStatusView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(appState.isConnected ? Color.green : Color.red)
                .frame(width: 8, height: 8)

            if appState.isConnected {
                Button("Disconnect") {
                    Task {
                        await appState.disconnect()
                    }
                }
            } else {
                Button("Connect") {
                    appState.showConnectionForm = true
                }
            }
        }
    }
}
