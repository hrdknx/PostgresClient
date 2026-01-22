import Foundation

struct QueryResult: Identifiable {
    let id = UUID()
    let columns: [QueryColumn]
    let rows: [[CellValue]]
    let rowsAffected: Int
    let executionTime: TimeInterval
    let query: String

    var isEmpty: Bool {
        rows.isEmpty
    }

    var rowCount: Int {
        rows.count
    }

    var columnCount: Int {
        columns.count
    }
}

struct QueryColumn: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let dataType: String
    let index: Int
}

enum CellValue: Hashable, CustomStringConvertible {
    case null
    case string(String)
    case int(Int64)
    case double(Double)
    case bool(Bool)
    case date(Date)
    case data(Data)
    case uuid(UUID)
    case json(String)

    var description: String {
        switch self {
        case .null:
            return "NULL"
        case .string(let value):
            return value
        case .int(let value):
            return String(value)
        case .double(let value):
            return String(value)
        case .bool(let value):
            return value ? "true" : "false"
        case .date(let value):
            return ISO8601DateFormatter().string(from: value)
        case .data(let value):
            return "[\(value.count) bytes]"
        case .uuid(let value):
            return value.uuidString
        case .json(let value):
            return value
        }
    }

    var isNull: Bool {
        if case .null = self { return true }
        return false
    }

    var stringValue: String? {
        switch self {
        case .null:
            return nil
        case .string(let value):
            return value
        case .int(let value):
            return String(value)
        case .double(let value):
            return String(value)
        case .bool(let value):
            return value ? "true" : "false"
        case .date(let value):
            return ISO8601DateFormatter().string(from: value)
        case .data:
            return nil
        case .uuid(let value):
            return value.uuidString
        case .json(let value):
            return value
        }
    }
}

struct QueryHistory: Identifiable {
    let id = UUID()
    let query: String
    let executedAt: Date
    let success: Bool
    let errorMessage: String?
    let rowCount: Int?
    let executionTime: TimeInterval?
}
