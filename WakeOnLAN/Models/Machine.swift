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
