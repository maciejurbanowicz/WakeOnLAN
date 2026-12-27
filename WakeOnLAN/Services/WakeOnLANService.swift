import Foundation
import Network

enum WOLError: Error, LocalizedError {
    case invalidMAC
    case sendFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidMAC:
            return "MAC address is not valid (expected 6 hex bytes)."
        case .sendFailed(let msg):
            return "Failed to send magic packet: \(msg)"
        }
    }
}

struct WakeOnLANService {

    /// Parses "AA:BB:CC:DD:EE:FF", "AA-BB-...", or "AABBCCDDEEFF" into 6 bytes.
    static func parseMAC(_ mac: String) -> [UInt8]? {
        let cleaned = mac
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
            .uppercased()
        guard cleaned.count == 12 else { return nil }

        var bytes: [UInt8] = []
        var idx = cleaned.startIndex
        while idx < cleaned.endIndex {
            let next = cleaned.index(idx, offsetBy: 2)
            guard let byte = UInt8(cleaned[idx..<next], radix: 16) else { return nil }
            bytes.append(byte)
            idx = next
        }
        return bytes
    }

    /// Builds the 102-byte magic packet: 6x0xFF followed by MAC repeated 16 times.
    static func buildMagicPacket(mac: [UInt8]) -> Data {
        var packet = Data(repeating: 0xFF, count: 6)
        for _ in 0..<16 {
            packet.append(contentsOf: mac)
        }
        return packet
    }

    static func send(macAddress: String,
                     broadcast: String = "255.255.255.255",
                     port: UInt16 = 9) async throws {
        guard let macBytes = parseMAC(macAddress) else {
            throw WOLError.invalidMAC
        }
        let packet = buildMagicPacket(mac: macBytes)

        let params = NWParameters.udp
        params.allowLocalEndpointReuse = true

        let host = NWEndpoint.Host(broadcast)
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            throw WOLError.sendFailed("Invalid port number: \(port)")
        }

        let connection = NWConnection(host: host, port: nwPort, using: params)

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            var hasResumed = false
            let resume: (Result<Void, Error>) -> Void = { result in
                guard !hasResumed else { return }
                hasResumed = true
                switch result {
                case .success: cont.resume()
                case .failure(let err): cont.resume(throwing: err)
                }
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: packet, completion: .contentProcessed { error in
                        connection.cancel()
                        if let error = error {
                            resume(.failure(WOLError.sendFailed(error.localizedDescription)))
                        } else {
                            resume(.success(()))
                        }
                    })
                case .failed(let error):
                    connection.cancel()
                    resume(.failure(WOLError.sendFailed(error.localizedDescription)))
                case .cancelled:
                    resume(.failure(WOLError.sendFailed("Connection cancelled")))
                default:
                    break
                }
            }
            connection.start(queue: .global(qos: .userInitiated))
        }
    }
}
