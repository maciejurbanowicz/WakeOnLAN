import Foundation

struct PingService {

    private static let pingURL = URL(fileURLWithPath: "/sbin/ping")

    /// Pings the host once with a timeout. Returns true if reachable.
    ///
    /// Note: requires the App Sandbox to be disabled, since /sbin/ping needs
    /// to be exec'd via Process.
    ///
    /// The default timeout is set below 1 second so the call can be used in a
    /// 1 Hz polling loop without overlapping cycles.
    static func ping(host: String, timeout: Double = 0.9) async -> Bool {
        await withCheckedContinuation { cont in
            let process = Process()
            process.executableURL = pingURL
            // -c 1    : send one ICMP echo
            // -W <ms> : per-packet reply timeout in milliseconds
            // -t <s>  : total timeout in seconds (safety net, min 1)
            // -q      : quiet output
            // --      : end of options, so a host starting with "-" is never
            //           read as a ping option
            let timeoutMs = max(100, Int(timeout * 1000))
            let totalTimeoutSec = max(1, Int(ceil(timeout)))
            process.arguments = [
                "-c", "1",
                "-W", "\(timeoutMs)",
                "-t", "\(totalTimeoutSec)",
                "-q",
                "--",
                host
            ]
            // Output is never read; discard it instead of allocating pipes.
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice

            // Resume from the termination callback instead of blocking a GCD
            // thread in waitUntilExit() for every ping in flight.
            // ping returns 0 on success, 2 when no reply within timeout,
            // 68 for unknown host, etc. Only 0 counts as up.
            process.terminationHandler = { p in
                cont.resume(returning: p.terminationStatus == 0)
            }

            do {
                try process.run()
            } catch {
                // run() failed, so the termination handler will never fire.
                process.terminationHandler = nil
                cont.resume(returning: false)
            }
        }
    }
}
