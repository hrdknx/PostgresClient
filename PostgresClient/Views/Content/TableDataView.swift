import SwiftUI

struct TableDataView: View {
    let table: TableInfo
    let postgresService: PostgresService

    @State private var columns: [ColumnInfo] = []
    @State private var result: QueryResult?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var currentPage = 0
    @State private var totalRows = 0
    @State private var editingCell: EditingCell?
    @State private var showAddRow = false
    @State private var showDeleteConfirm = false
    @State private var rowToDelete: Int?

    private let pageSize = 100

    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            HStack {
                Text(table.fullName)
                    .font(.headline)

                Spacer()

                if totalRows > 0 {
                    Text("\(totalRows) rows")
                        .foregroundStyle(.secondary)
                }

                Button {
                    showAddRow = true
                } label: {
                    Label("Add Row", systemImage: "plus")
                }

                Button {
                    Task { await loadData() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(isLoading)
            }
            .padding()

            Divider()

            // Data Grid
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = errorMessage {
                ContentUnavailableView(
                    "Error",
                    systemImage: "exclamationmark.triangle",
                    description: Text(error)
                )
            } else if let result = result {
                DataGridView(
                    result: result,
                    columns: columns,
                    editingCell: $editingCell,
                    onCellEdit: { row, column, newValue in
                        Task { await updateCell(row: row, column: column, newValue: newValue) }
                    },
                    onDeleteRow: { row in
                        rowToDelete = row
                        showDeleteConfirm = true
                    }
                )
            } else {
                ContentUnavailableView(
                    "No Data",
                    systemImage: "table",
                    description: Text("No data loaded")
                )
            }

            // Pagination
            if totalRows > pageSize {
                Divider()
                HStack {
                    Button {
                        currentPage = max(0, currentPage - 1)
                        Task { await loadData() }
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .disabled(currentPage == 0)

                    Text("Page \(currentPage + 1) of \(totalPages)")

                    Button {
                        currentPage = min(totalPages - 1, currentPage + 1)
                        Task { await loadData() }
                    } label: {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(currentPage >= totalPages - 1)
                }
                .padding()
            }
        }
        .task(id: table.id) {
            await loadColumns()
            await loadRowCount()
            await loadData()
        }
        .sheet(isPresented: $showAddRow) {
            AddRowView(
                table: table,
                columns: columns,
                postgresService: postgresService,
                onSave: {
                    Task {
                        await loadRowCount()
                        await loadData()
                    }
                }
            )
        }
        .alert("Delete Row", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                if let row = rowToDelete {
                    Task { await deleteRow(at: row) }
                }
            }
        } message: {
            Text("Are you sure you want to delete this row? This action cannot be undone.")
        }
    }

    private var totalPages: Int {
        max(1, (totalRows + pageSize - 1) / pageSize)
    }

    private func loadColumns() async {
        do {
            columns = try await postgresService.fetchColumns(schema: table.schema, table: table.name)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadRowCount() async {
        do {
            totalRows = try await postgresService.fetchTableRowCount(schema: table.schema, table: table.name)
        } catch {
            // Non-critical error
        }
    }

    private func loadData() async {
        isLoading = true
        errorMessage = nil

        do {
            result = try await postgresService.fetchTableData(
                schema: table.schema,
                table: table.name,
                limit: pageSize,
                offset: currentPage * pageSize
            )
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    private func updateCell(row: Int, column: Int, newValue: String) async {
        guard let primaryKey = columns.first(where: { $0.isPrimaryKey }),
              let result = result,
              row < result.rows.count else { return }

        let pkColumnIndex = columns.firstIndex(where: { $0.isPrimaryKey }) ?? 0
        guard pkColumnIndex < result.rows[row].count,
              let pkValue = result.rows[row][pkColumnIndex].stringValue else { return }

        let columnName = columns[column].name

        do {
            try await postgresService.updateRow(
                schema: table.schema,
                table: table.name,
                primaryKey: primaryKey.name,
                primaryKeyValue: pkValue,
                values: [columnName: newValue]
            )
            await loadData()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteRow(at row: Int) async {
        guard let primaryKey = columns.first(where: { $0.isPrimaryKey }),
              let result = result,
              row < result.rows.count else { return }

        let pkColumnIndex = columns.firstIndex(where: { $0.isPrimaryKey }) ?? 0
        guard pkColumnIndex < result.rows[row].count,
              let pkValue = result.rows[row][pkColumnIndex].stringValue else { return }

        do {
            try await postgresService.deleteRow(
                schema: table.schema,
                table: table.name,
                primaryKey: primaryKey.name,
                primaryKeyValue: pkValue
            )
            await loadRowCount()
            await loadData()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct EditingCell: Equatable {
    let row: Int
    let column: Int
}

struct AddRowView: View {
    let table: TableInfo
    let columns: [ColumnInfo]
    let postgresService: PostgresService
    let onSave: () -> Void

    @Environment(\.dismiss) var dismiss
    @State private var values: [String: String] = [:]
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            Text("Add Row to \(table.name)")
                .font(.headline)
                .padding()

            Divider()

            Form {
                ForEach(columns.filter { !$0.isPrimaryKey || $0.defaultValue == nil }) { column in
                    HStack {
                        Text(column.name)
                            .frame(width: 120, alignment: .leading)
                        TextField(column.dataType, text: binding(for: column.name))
                            .textFieldStyle(.roundedBorder)
                    }
                }

                if let error = errorMessage {
                    Text(error)
                        .foregroundStyle(.red)
                }
            }
            .formStyle(.grouped)
            .padding()

            Divider()

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(isSaving)
            }
            .padding()
        }
        .frame(width: 400, height: 400)
    }

    private func binding(for key: String) -> Binding<String> {
        Binding(
            get: { values[key] ?? "" },
            set: { values[key] = $0 }
        )
    }

    private func save() {
        isSaving = true
        errorMessage = nil

        Task {
            do {
                try await postgresService.insertRow(
                    schema: table.schema,
                    table: table.name,
                    values: values.filter { !$0.value.isEmpty }
                )
                await MainActor.run {
                    onSave()
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isSaving = false
                }
            }
        }
    }
}
