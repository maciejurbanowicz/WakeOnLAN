import Foundation

enum MachineStatus: Equatable {
    case unknown
    case online
    case offline
    case checking
}

struct Machine: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var macAddress: String        // "AA:BB:CC:DD:EE:FF", "AA-BB-...", or "AABBCCDDEEFF"
    var host: String              // IP or hostname used for ping
    var broadcastAddress: String = "255.255.255.255"
    var port: UInt16 = 9

    // Not persisted - transient UI state
    var status: MachineStatus = .unknown

    enum CodingKeys: String, CodingKey {
        case id, name, macAddress, host, broadcastAddress, port
    }
}

// Custom decoding lives in an extension so the memberwise initializer is kept.
// Synthesized Decodable ignores property defaults and throws on any missing
// key, which would make old saved data unreadable as soon as a field is added.
// Optional/defaulted fields are therefore decoded with `decodeIfPresent`.
// When adding a new field in future, decode it the same way.
extension Machine {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        macAddress = try c.decode(String.self, forKey: .macAddress)
        host = try c.decodeIfPresent(String.self, forKey: .host) ?? ""
        broadcastAddress = try c.decodeIfPresent(String.self, forKey: .broadcastAddress) ?? "255.255.255.255"
        port = try c.decodeIfPresent(UInt16.self, forKey: .port) ?? 9
        status = .unknown
    }
}
