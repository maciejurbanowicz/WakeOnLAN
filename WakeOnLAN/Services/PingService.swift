import Foundation

struct PingService {

    /// Pings the host once with a timeout. Returns true if reachable.
    ///
    /// Note: requires the App Sandbox to be disabled, since /sbin/ping needs
    /// to be exec'd via Process.
    ///
    /// The default timeout is set below 1 second so the call can be used in a
    /// 1 Hz polling loop without overlapping cycles.
    static func ping(host: String, timeout: Double = 0.9) async -> Bool {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.launchPath = "/sbin/ping"
                // -c 1    : send one ICMP echo
                // -W <ms> : per-packet reply timeout in milliseconds
                // -t <s>  : total timeout in seconds (safety net, min 1)
                // -q      : quiet output
                let timeoutMs = max(100, Int(timeout * 1000))
                let totalTimeoutSec = max(1, Int(ceil(timeout)))
                process.arguments = [
                    "-c", "1",
                    "-W", "\(timeoutMs)",
                    "-t", "\(totalTimeoutSec)",
                    "-q",
                    host
                ]
                process.standardOutput = Pipe()
                process.standardError = Pipe()

                do {
                    try process.run()
                    process.waitUntilExit()
                    // ping returns 0 on success, 2 when no reply within timeout,
                    // 68 for unknown host, etc. Only 0 counts as up.
                    cont.resume(returning: process.terminationStatus == 0)
                } catch {
                    cont.resume(returning: false)
                }
            }
        }
    }
}
