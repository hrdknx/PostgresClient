import SwiftUI

struct SidebarView: View {
    @ObservedObject var viewModel: BrowserViewModel
    @Binding var selectedTable: TableInfo?

    var body: some View {
        Group {
            if viewModel.isLoading {
                ProgressView("Loading schema...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.schemas.isEmpty {
                ContentUnavailableView(
                    "No Connection",
                    systemImage: "network.slash",
                    description: Text("Connect to a database to browse tables")
                )
            } else {
                List(selection: $selectedTable) {
                    ForEach(viewModel.schemas) { schema in
                        Section(schema.name) {
                            ForEach(schema.tables) { table in
                                TableRowView(table: table)
                                    .tag(table)
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .frame(minWidth: 200)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    Task {
                        await viewModel.refresh()
                    }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLoading)
                .help("Refresh schema")
            }
        }
    }
}

struct TableRowView: View {
    let table: TableInfo

    var body: some View {
        HStack {
            Image(systemName: "tablecells")
                .foregroundStyle(.secondary)
            Text(table.name)
        }
    }
}
