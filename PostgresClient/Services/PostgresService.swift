import Foundation
import PostgresNIO
import NIOCore
import NIOPosix
import NIOSSL

actor PostgresService {
    private var connection: PostgresConnection?
    private let eventLoopGroup = MultiThreadedEventLoopGroup(numberOfThreads: 1)

    var isConnected: Bool {
        connection != nil
    }

    func connect(config: ConnectionConfig, password: String) async throws {
        let tls: PostgresConnection.Configuration.TLS
        if config.sslMode == .disable {
            tls = .disable
        } else {
            let tlsConfig = TLSConfiguration.makeClientConfiguration()
            let sslContext = try NIOSSLContext(configuration: tlsConfig)
            tls = .prefer(sslContext)
        }

        let configuration = PostgresConnection.Configuration(
            host: config.host,
            port: config.port,
            username: config.username,
            password: password,
            database: config.database,
            tls: tls
        )

        connection = try await PostgresConnection.connect(
            on: eventLoopGroup.next(),
            configuration: configuration,
            id: 1,
            logger: .init(label: "postgres-client")
        )
    }

    func connect(config: ConnectionConfig) async throws {
        throw PostgresError.noPassword
    }

    func disconnect() async {
        try? await connection?.close()
        connection = nil
    }

    func executeQuery(_ sql: String) async throws -> QueryResult {
        guard let connection = connection else {
            throw PostgresError.notConnected
        }

        let startTime = Date()

        let rows = try await connection.query(PostgresQuery(stringLiteral: sql), logger: .init(label: "query"))

        var columns: [QueryColumn] = []
        var resultRows: [[CellValue]] = []
        var rowsAffected = 0

        for try await row in rows {
            if columns.isEmpty {
                columns = row.makeRandomAccess().enumerated().map { index, column in
                    QueryColumn(
                        name: column.columnName,
                        dataType: String(describing: column.dataType),
                        index: index
                    )
                }
            }

            let cellValues = row.makeRandomAccess().map { column -> CellValue in
                convertToCell(column)
            }
            resultRows.append(cellValues)
            rowsAffected += 1
        }

        let executionTime = Date().timeIntervalSince(startTime)

        return QueryResult(
            columns: columns,
            rows: resultRows,
            rowsAffected: rowsAffected,
            executionTime: executionTime,
            query: sql
        )
    }

    private func convertToCell(_ column: PostgresCell) -> CellValue {
        do {
            if let value = try? column.decode(String.self) {
                return .string(value)
            }
            if let value = try? column.decode(Int64.self) {
                return .int(value)
            }
            if let value = try? column.decode(Int.self) {
                return .int(Int64(value))
            }
            if let value = try? column.decode(Double.self) {
                return .double(value)
            }
            if let value = try? column.decode(Bool.self) {
                return .bool(value)
            }
            if let value = try? column.decode(UUID.self) {
                return .uuid(value)
            }
            if let value = try? column.decode(Date.self) {
                return .date(value)
            }
            if let value = try? column.decode([UInt8].self) {
                return .data(Data(value))
            }
            return .null
        }
    }

    // MARK: - Schema Queries

    func fetchDatabases() async throws -> [String] {
        let result = try await executeQuery("""
            SELECT datname FROM pg_database
            WHERE datistemplate = false
            ORDER BY datname
            """)
        return result.rows.compactMap { $0.first?.stringValue }
    }

    func fetchSchemas() async throws -> [String] {
        let result = try await executeQuery("""
            SELECT schema_name FROM information_schema.schemata
            WHERE schema_name NOT IN ('pg_catalog', 'information_schema', 'pg_toast')
            ORDER BY schema_name
            """)
        return result.rows.compactMap { $0.first?.stringValue }
    }

    func fetchTables(schema: String) async throws -> [TableInfo] {
        let result = try await executeQuery("""
            SELECT table_name
            FROM information_schema.tables
            WHERE table_schema = '\(schema)'
            AND table_type = 'BASE TABLE'
            ORDER BY table_name
            """)
        return result.rows.compactMap { row -> TableInfo? in
            guard let name = row.first?.stringValue else { return nil }
            return TableInfo(name: name, schema: schema)
        }
    }

    func fetchColumns(schema: String, table: String) async throws -> [ColumnInfo] {
        let result = try await executeQuery("""
            SELECT
                c.column_name,
                c.data_type,
                c.is_nullable,
                c.column_default,
                c.ordinal_position,
                CASE WHEN pk.column_name IS NOT NULL THEN true ELSE false END as is_primary_key
            FROM information_schema.columns c
            LEFT JOIN (
                SELECT ku.column_name
                FROM information_schema.table_constraints tc
                JOIN information_schema.key_column_usage ku
                    ON tc.constraint_name = ku.constraint_name
                WHERE tc.table_schema = '\(schema)'
                AND tc.table_name = '\(table)'
                AND tc.constraint_type = 'PRIMARY KEY'
            ) pk ON c.column_name = pk.column_name
            WHERE c.table_schema = '\(schema)'
            AND c.table_name = '\(table)'
            ORDER BY c.ordinal_position
            """)

        return result.rows.compactMap { row -> ColumnInfo? in
            guard row.count >= 6,
                  let name = row[0].stringValue,
                  let dataType = row[1].stringValue,
                  let isNullableStr = row[2].stringValue,
                  case .int(let ordinal) = row[4] else {
                return nil
            }

            let isPK: Bool
            if case .bool(let pk) = row[5] {
                isPK = pk
            } else {
                isPK = false
            }

            return ColumnInfo(
                name: name,
                dataType: dataType,
                isNullable: isNullableStr == "YES",
                isPrimaryKey: isPK,
                defaultValue: row[3].stringValue,
                ordinalPosition: Int(ordinal)
            )
        }
    }

    func fetchTableData(schema: String, table: String, limit: Int = 100, offset: Int = 0) async throws -> QueryResult {
        try await executeQuery("""
            SELECT * FROM "\(schema)"."\(table)"
            LIMIT \(limit) OFFSET \(offset)
            """)
    }

    func fetchTableRowCount(schema: String, table: String) async throws -> Int {
        let result = try await executeQuery("""
            SELECT COUNT(*) FROM "\(schema)"."\(table)"
            """)
        if let firstRow = result.rows.first,
           let firstCell = firstRow.first,
           case .int(let count) = firstCell {
            return Int(count)
        }
        return 0
    }

    // MARK: - CRUD Operations

    func insertRow(schema: String, table: String, values: [String: String]) async throws {
        let columns = values.keys.joined(separator: ", ")
        let placeholders = values.values.map { "'\($0.replacingOccurrences(of: "'", with: "''"))'" }.joined(separator: ", ")

        _ = try await executeQuery("""
            INSERT INTO "\(schema)"."\(table)" (\(columns))
            VALUES (\(placeholders))
            """)
    }

    func updateRow(schema: String, table: String, primaryKey: String, primaryKeyValue: String, values: [String: String]) async throws {
        let setClause = values.map { key, value in
            "\(key) = '\(value.replacingOccurrences(of: "'", with: "''"))'"
        }.joined(separator: ", ")

        _ = try await executeQuery("""
            UPDATE "\(schema)"."\(table)"
            SET \(setClause)
            WHERE "\(primaryKey)" = '\(primaryKeyValue)'
            """)
    }

    func deleteRow(schema: String, table: String, primaryKey: String, primaryKeyValue: String) async throws {
        _ = try await executeQuery("""
            DELETE FROM "\(schema)"."\(table)"
            WHERE "\(primaryKey)" = '\(primaryKeyValue)'
            """)
    }

    deinit {
        try? eventLoopGroup.syncShutdownGracefully()
    }
}

enum PostgresError: LocalizedError {
    case notConnected
    case noPassword
    case queryFailed(String)

    var errorDescription: String? {
        switch self {
        case .notConnected:
            return "Not connected to database"
        case .noPassword:
            return "Password required"
        case .queryFailed(let message):
            return "Query failed: \(message)"
        }
    }
}
