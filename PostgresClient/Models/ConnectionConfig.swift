import Foundation

struct ConnectionConfig: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var host: String
    var port: Int
    var database: String
    var username: String
    var sslMode: SSLMode

    enum SSLMode: String, Codable, CaseIterable {
        case disable
        case require
        case prefer
    }

    init(
        id: UUID = UUID(),
        name: String = "",
        host: String = "localhost",
        port: Int = 5432,
        database: String = "postgres",
        username: String = "postgres",
        sslMode: SSLMode = .disable
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
        self.database = database
        self.username = username
        self.sslMode = sslMode
    }

    var displayName: String {
        name.isEmpty ? "\(username)@\(host):\(port)/\(database)" : name
    }
}
