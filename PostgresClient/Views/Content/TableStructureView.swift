import SwiftUI

struct TableStructureView: View {
    let table: TableInfo
    let postgresService: PostgresService

    @State private var columns: [ColumnInfo] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Structure: \(table.fullName)")
                    .font(.headline)
                Spacer()

                Button {
                    Task { await loadStructure() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(isLoading)
            }
            .padding()

            Divider()

            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = errorMessage {
                ContentUnavailableView(
                    "Error",
                    systemImage: "exclamationmark.triangle",
                    description: Text(error)
                )
            } else {
                Table(columns) {
                    TableColumn("Name", value: \.name)
                        .width(min: 100, ideal: 150)

                    TableColumn("Type", value: \.dataType)
                        .width(min: 80, ideal: 120)

                    TableColumn("Nullable") { column in
                        Image(systemName: column.isNullable ? "checkmark" : "xmark")
                            .foregroundStyle(column.isNullable ? .green : .red)
                    }
                    .width(70)

                    TableColumn("Primary Key") { column in
                        if column.isPrimaryKey {
                            Image(systemName: "key.fill")
                                .foregroundStyle(.yellow)
                        }
                    }
                    .width(80)

                    TableColumn("Default") { column in
                        Text(column.defaultValue ?? "-")
                            .foregroundStyle(column.defaultValue == nil ? .secondary : .primary)
                    }
                    .width(min: 100, ideal: 150)
                }
                .tableStyle(.inset(alternatesRowBackgrounds: true))
            }
        }
        .task(id: table.id) {
            await loadStructure()
        }
    }

    private func loadStructure() async {
        isLoading = true
        errorMessage = nil

        do {
            columns = try await postgresService.fetchColumns(schema: table.schema, table: table.name)
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}
