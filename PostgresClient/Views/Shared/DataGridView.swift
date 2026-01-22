import SwiftUI

struct DataGridView: View {
    let result: QueryResult
    let columns: [ColumnInfo]
    @Binding var editingCell: EditingCell?
    var onCellEdit: ((Int, Int, String) -> Void)?
    var onDeleteRow: ((Int) -> Void)?

    @State private var editValue = ""
    @State private var columnWidths: [Int: CGFloat] = [:]

    private let minColumnWidth: CGFloat = 100
    private let maxColumnWidth: CGFloat = 300
    private let rowHeight: CGFloat = 28

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                Section {
                    ForEach(Array(result.rows.enumerated()), id: \.offset) { rowIndex, row in
                        HStack(spacing: 0) {
                            // Row actions
                            if onDeleteRow != nil {
                                Button {
                                    onDeleteRow?(rowIndex)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                                .frame(width: 30)
                            }

                            // Data cells
                            ForEach(Array(row.enumerated()), id: \.offset) { colIndex, cell in
                                cellView(cell: cell, row: rowIndex, column: colIndex)
                                    .frame(width: columnWidth(for: colIndex), height: rowHeight)
                                    .border(Color.gray.opacity(0.2), width: 0.5)
                            }
                        }
                        .background(rowIndex % 2 == 0 ? Color.clear : Color.gray.opacity(0.05))
                    }
                } header: {
                    headerRow
                }
            }
        }
    }

    private var headerRow: some View {
        HStack(spacing: 0) {
            if onDeleteRow != nil {
                Text("")
                    .frame(width: 30, height: rowHeight)
            }

            ForEach(Array(result.columns.enumerated()), id: \.offset) { index, column in
                HStack {
                    Text(column.name)
                        .font(.system(.caption, design: .monospaced, weight: .semibold))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 6)
                .frame(width: columnWidth(for: index), height: rowHeight)
                .background(Color(nsColor: .controlBackgroundColor))
                .border(Color.gray.opacity(0.3), width: 0.5)
            }
        }
    }

    @ViewBuilder
    private func cellView(cell: CellValue, row: Int, column: Int) -> some View {
        let isEditing = editingCell?.row == row && editingCell?.column == column
        let canEdit = onCellEdit != nil && column < columns.count && !columns[column].isPrimaryKey

        if isEditing {
            TextField("", text: $editValue, onCommit: {
                onCellEdit?(row, column, editValue)
                editingCell = nil
            })
            .textFieldStyle(.plain)
            .font(.system(.caption, design: .monospaced))
            .padding(.horizontal, 6)
            .onAppear {
                editValue = cell.stringValue ?? ""
            }
        } else {
            HStack {
                if cell.isNull {
                    Text("NULL")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .italic()
                } else {
                    Text(cell.description)
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(1)
                }
                Spacer()
            }
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                if canEdit {
                    editingCell = EditingCell(row: row, column: column)
                }
            }
        }
    }

    private func columnWidth(for index: Int) -> CGFloat {
        if let cached = columnWidths[index] {
            return cached
        }

        // Calculate based on header and first few rows
        let headerWidth = CGFloat(result.columns[index].name.count * 8 + 20)
        var maxDataWidth: CGFloat = 0

        for row in result.rows.prefix(20) {
            if index < row.count {
                let cellWidth = CGFloat(row[index].description.count * 7 + 20)
                maxDataWidth = max(maxDataWidth, cellWidth)
            }
        }

        let width = min(maxColumnWidth, max(minColumnWidth, max(headerWidth, maxDataWidth)))

        DispatchQueue.main.async {
            columnWidths[index] = width
        }

        return width
    }
}

// Read-only version for query results
struct ReadOnlyDataGridView: View {
    let result: QueryResult

    private let rowHeight: CGFloat = 24
    private let columnWidth: CGFloat = 150

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                Section {
                    ForEach(Array(result.rows.enumerated()), id: \.offset) { rowIndex, row in
                        HStack(spacing: 0) {
                            ForEach(Array(row.enumerated()), id: \.offset) { colIndex, cell in
                                HStack {
                                    if cell.isNull {
                                        Text("NULL")
                                            .font(.system(.caption, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .italic()
                                    } else {
                                        Text(cell.description)
                                            .font(.system(.caption, design: .monospaced))
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 6)
                                .frame(width: columnWidth, height: rowHeight)
                                .border(Color.gray.opacity(0.2), width: 0.5)
                            }
                        }
                        .background(rowIndex % 2 == 0 ? Color.clear : Color.gray.opacity(0.05))
                    }
                } header: {
                    HStack(spacing: 0) {
                        ForEach(result.columns) { column in
                            HStack {
                                Text(column.name)
                                    .font(.system(.caption, design: .monospaced, weight: .semibold))
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 6)
                            .frame(width: columnWidth, height: rowHeight)
                            .background(Color(nsColor: .controlBackgroundColor))
                            .border(Color.gray.opacity(0.3), width: 0.5)
                        }
                    }
                }
            }
        }
    }
}
