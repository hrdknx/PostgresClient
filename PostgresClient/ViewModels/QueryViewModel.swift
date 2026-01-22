import Foundation

@MainActor
class QueryViewModel: ObservableObject {
    @Published var query = ""
    @Published var result: QueryResult?
    @Published var isExecuting = false
    @Published var errorMessage: String?
    @Published var history: [QueryHistory] = []

    private let postgresService: PostgresService

    init(postgresService: PostgresService) {
        self.postgresService = postgresService
    }

    func execute() async {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return }

        isExecuting = true
        errorMessage = nil
        result = nil

        let startTime = Date()

        do {
            let queryResult = try await postgresService.executeQuery(trimmedQuery)
            result = queryResult

            history.insert(QueryHistory(
                query: trimmedQuery,
                executedAt: Date(),
                success: true,
                errorMessage: nil,
                rowCount: queryResult.rowCount,
                executionTime: queryResult.executionTime
            ), at: 0)
        } catch {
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

        isExecuting = false
    }

    func loadFromHistory(_ item: QueryHistory) {
        query = item.query
    }

    func clearHistory() {
        history.removeAll()
    }
}
