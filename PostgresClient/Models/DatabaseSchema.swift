import Foundation

struct DatabaseInfo: Identifiable, Hashable {
    let id = UUID()
    let name: String
    var schemas: [SchemaInfo] = []
}

struct SchemaInfo: Identifiable, Hashable {
    let id = UUID()
    let name: String
    var tables: [TableInfo] = []
}

struct TableInfo: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let schema: String
    var columns: [ColumnInfo] = []
    var primaryKeyColumns: [String] = []
    var rowCount: Int?

    var fullName: String {
        "\(schema).\(name)"
    }
}

struct ColumnInfo: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let dataType: String
    let isNullable: Bool
    let isPrimaryKey: Bool
    let defaultValue: String?
    let ordinalPosition: Int

    var typeDisplay: String {
        var display = dataType
        if !isNullable {
            display += " NOT NULL"
        }
        if isPrimaryKey {
            display += " PK"
        }
        return display
    }
}

struct ForeignKeyInfo: Identifiable, Hashable {
    let id = UUID()
    let constraintName: String
    let columnName: String
    let referencedTable: String
    let referencedColumn: String
}

struct IndexInfo: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let columns: [String]
    let isUnique: Bool
    let isPrimary: Bool
}
