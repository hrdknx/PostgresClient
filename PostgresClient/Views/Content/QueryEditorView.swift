import SwiftUI

struct QueryEditorView: View {
    let postgresService: PostgresService

    @State private var query = "SELECT * FROM "
    @State private var result: QueryResult?
    @State private var isExecuting = false
    @State private var errorMessage: String?
    @State private var history: [QueryHistory] = []
    @State private var showHistory = false

    var body: some View {
        VSplitView {
            // Query Editor
            VStack(spacing: 0) {
                HStack {
                    Text("Query Editor")
                        .font(.headline)
                    Spacer()

                    Button {
                        showHistory.toggle()
                    } label: {
                        Label("History", systemImage: "clock")
                    }

                    Button {
                        executeQuery()
                    } label: {
                        Label("Execute", systemImage: "play.fill")
                    }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(isExecuting || query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding()

                Divider()

                TextEditor(text: $query)
                    .font(.system(.body, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(Color(nsColor: .textBackgroundColor))
            }
            .frame(minHeight: 150)

            // Results
            VStack(spacing: 0) {
                HStack {
                    if let result = result {
                        Text("\(result.rowCount) rows")
                        Text("(\(String(format: "%.2f", result.executionTime * 1000)) ms)")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()

                    if let error = errorMessage {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)

                Divider()

                if isExecuting {
                    ProgressView("Executing...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = errorMessage {
                    ScrollView {
                        Text(error)
                            .font(.system(.body, design: .monospaced))
                            .foregroundStyle(.red)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else if let result = result {
                    if result.isEmpty {
                        ContentUnavailableView(
                            "No Results",
                            systemImage: "doc.text",
                            description: Text("Query executed successfully but returned no rows")
                        )
                    } else {
                        ReadOnlyDataGridView(result: result)
                    }
                } else {
                    ContentUnavailableView(
                        "No Query",
                        systemImage: "terminal",
                        description: Text("Enter a SQL query and press Cmd+Return to execute")
                    )
                }
            }
        }
        .sheet(isPresented: $showHistory) {
            QueryHistoryView(history: history) { selectedQuery in
                query = selectedQuery
                showHistory = false
            }
        }
    }

    private func executeQuery() {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return }

        isExecuting = true
        errorMessage = nil
        result = nil

        Task {
            let startTime = Date()
            do {
                let queryResult = try await postgresService.executeQuery(trimmedQuery)
                await MainActor.run {
                    result = queryResult
                    history.insert(QueryHistory(
                        query: trimmedQuery,
                        executedAt: Date(),
                        success: true,
                        errorMessage: nil,
                        rowCount: queryResult.rowCount,
                        executionTime: queryResult.executionTime
                    ), at: 0)
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    history.insert(QueryHistory(
                        query: trimmedQuery,
                        executedAt: Date(),
                        success: false,
                        errorMessage: error.localizedDescription,
                        rowCount: nil,
                        executionTime: Date().timeIntervalSince(startTime)
                    ), at: 0)
                }
            }

            await MainActor.run {
                isExecuting = false
            }
        }
    }
}

struct QueryHistoryView: View {
    let history: [QueryHistory]
    let onSelect: (String) -> Void

    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Query History")
                    .font(.headline)
                Spacer()
                Button("Done") { dismiss() }
            }
            .padding()

            Divider()

            if history.isEmpty {
                ContentUnavailableView(
                    "No History",
                    systemImage: "clock",
                    description: Text("Executed queries will appear here")
                )
            } else {
                List(history) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: item.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(item.success ? .green : .red)

                            Text(item.executedAt, style: .time)
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            if let rows = item.rowCount {
                                Text("\(rows) rows")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text(item.query)
                            .font(.system(.caption, design: .monospaced))
                            .lineLimit(2)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        onSelect(item.query)
                    }
                }
            }
        }
        .frame(width: 500, height: 400)
    }
}
