import Foundation

@MainActor
class BrowserViewModel: ObservableObject {
    @Published var schemas: [SchemaInfo] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    var postgresService: PostgresService?

    func loadSchema() async {
        guard let service = postgresService else { return }

        isLoading = true
        errorMessage = nil

        do {
            let schemaNames = try await service.fetchSchemas()

            var loadedSchemas: [SchemaInfo] = []
            for schemaName in schemaNames {
                let tables = try await service.fetchTables(schema: schemaName)
                loadedSchemas.append(SchemaInfo(name: schemaName, tables: tables))
            }

            schemas = loadedSchemas
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    func loadColumns(for table: TableInfo) async -> [ColumnInfo] {
        guard let service = postgresService else { return [] }

        do {
            return try await service.fetchColumns(schema: table.schema, table: table.name)
        } catch {
            errorMessage = error.localizedDescription
            return []
        }
    }

    func clear() {
        schemas = []
        errorMessage = nil
    }

    func refresh() async {
        await loadSchema()
    }
}
