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

    /// Parses "AA:BB:CC:DD:EE:FF", "AA-BB-...", "aabb.ccdd.eeff" (Cisco) or
    /// "AABBCCDDEEFF" into 6 bytes. Separators and surrounding whitespace are
    /// ignored; anything else that isn't a hex digit makes the MAC invalid.
    static func parseMAC(_ mac: String) -> [UInt8]? {
        let separators: Set<Character> = [":", "-", "."]
        let digits = mac.filter { !separators.contains($0) && !$0.isWhitespace }
        // Check every character explicitly: UInt8(_:radix:) alone would also
        // accept a leading "+" (e.g. "+A" parses as 10).
        guard digits.count == 12, digits.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }

        var bytes: [UInt8] = []
        var idx = digits.startIndex
        while idx < digits.endIndex {
            let next = digits.index(idx, offsetBy: 2)
            guard let byte = UInt8(digits[idx..<next], radix: 16) else { return nil }
            bytes.append(byte)
            idx = next
        }
        return bytes
    }

    /// Canonical display/storage form: "AA:BB:CC:DD:EE:FF".
    static func formatMAC(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02X", $0) }.joined(separator: ":")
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
                     port: UInt16 = 9,
                     timeout: TimeInterval = 3) async throws {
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

        // Serial queue: every connection callback and the timeout below run on
        // it one at a time, so `hasResumed` is never touched concurrently.
        let queue = DispatchQueue(label: "WakeOnLANService.send", qos: .userInitiated)

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            var hasResumed = false
            // Always called on `queue`. Resumes exactly once, then tears down the
            // connection. Resuming *before* cancel() means the `.cancelled` state
            // that cancel() triggers can never be mistaken for a failure.
            let finish: (Result<Void, Error>) -> Void = { result in
                guard !hasResumed else { return }
                hasResumed = true
                switch result {
                case .success: cont.resume()
                case .failure(let err): cont.resume(throwing: err)
                }
                connection.stateUpdateHandler = nil
                connection.cancel()
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: packet, completion: .contentProcessed { error in
                        if let error = error {
                            finish(.failure(WOLError.sendFailed(error.localizedDescription)))
                        } else {
                            finish(.success(()))
                        }
                    })
                case .waiting(let error):
                    // No route / no network / local network access denied.
                    // Without this the call would wait forever.
                    finish(.failure(WOLError.sendFailed(error.localizedDescription)))
                case .failed(let error):
                    finish(.failure(WOLError.sendFailed(error.localizedDescription)))
                case .cancelled:
                    finish(.failure(WOLError.sendFailed("Connection cancelled")))
                default:
                    break
                }
            }

            // Safety net in case the connection never reaches a final state.
            queue.asyncAfter(deadline: .now() + timeout) {
                finish(.failure(WOLError.sendFailed("Timed out after \(Int(timeout)) s")))
            }

            connection.start(queue: queue)
        }
    }
}
