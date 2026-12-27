import Foundation
import SwiftUI

@MainActor
final class MachineStore: ObservableObject {
    @Published var machines: [Machine] = []

    private let storageKey = "machines.v1"

    /// Polling interval per machine, in nanoseconds.
    private let pollIntervalNanos: UInt64 = 1_000_000_000  // 1 second

    /// One ticker per machine. Keyed by machine ID so we can start/stop
    /// independently on add/remove/edit.
    private var tickers: [UUID: Task<Void, Never>] = [:]

    init() {
        load()
        startTickers(for: machines)
    }

    deinit {
        for task in tickers.values { task.cancel() }
    }

    // MARK: - Persistence

    func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return  // First run: nothing stored yet.
        }
        do {
            machines = try JSONDecoder().decode([Machine].self, from: data)
        } catch {
            // Don't let the next save() silently overwrite data we couldn't
            // read: keep a copy of the raw bytes under a separate key first.
            let backupKey = "\(storageKey).unreadable-\(Int(Date().timeIntervalSince1970))"
            UserDefaults.standard.set(data, forKey: backupKey)
            NSLog("WakeOnLAN: could not decode saved machines (\(error)). Raw data kept under '\(backupKey)'.")
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(machines) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    // MARK: - Mutations

    func add(_ machine: Machine) {
        machines.append(machine)
        save()
        startTicker(for: machine.id)
    }

    func remove(at offsets: IndexSet) {
        let removed = offsets.map { machines[$0] }
        machines.remove(atOffsets: offsets)
        save()
        for m in removed {
            stopTicker(for: m.id)
        }
    }

    func remove(id: UUID) {
        guard let idx = machines.firstIndex(where: { $0.id == id }) else { return }
        machines.remove(at: idx)
        save()
        stopTicker(for: id)
    }

    /// Replace an existing machine with updated fields (id-matched).
    /// Restarts its ticker in case host changed.
    func update(_ machine: Machine) {
        guard let idx = machines.firstIndex(where: { $0.id == machine.id }) else { return }
        // Preserve runtime status so edits don't flash the indicator off.
        var updated = machine
        updated.status = machines[idx].status
        machines[idx] = updated
        save()
        // Restart ticker — host may have changed.
        stopTicker(for: machine.id)
        startTicker(for: machine.id)
    }

    // MARK: - Wake-on-LAN

    func wake(_ machine: Machine) async -> Result<Void, Error> {
        do {
            try await WakeOnLANService.send(
                macAddress: machine.macAddress,
                broadcast: machine.broadcastAddress,
                port: machine.port
            )
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    // MARK: - Status polling

    /// Ping a single machine once and update its status.
    func refreshStatus(for id: UUID) async {
        guard let idx = machines.firstIndex(where: { $0.id == id }) else { return }
        let host = machines[idx].host
        // Only flip to .checking on the first-ever poll so the indicator
        // doesn't blink every second.
        if machines[idx].status == .unknown {
            machines[idx].status = .checking
        }
        let reachable = await PingService.ping(host: host)
        if let newIdx = machines.firstIndex(where: { $0.id == id }) {
            let newStatus: MachineStatus = reachable ? .online : .offline
            if machines[newIdx].status != newStatus {
                machines[newIdx].status = newStatus
            }
        }
    }

    // MARK: - Per-machine tickers

    private func startTickers(for machines: [Machine]) {
        for m in machines { startTicker(for: m.id) }
    }

    private func startTicker(for id: UUID) {
        // Cancel any pre-existing ticker for this id (idempotent).
        tickers[id]?.cancel()

        let interval = pollIntervalNanos
        let task = Task { [weak self] in
            // Immediate first ping so the indicator updates quickly after add/edit.
            await self?.refreshStatus(for: id)
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: interval)
                if Task.isCancelled { break }
                await self?.refreshStatus(for: id)
            }
        }
        tickers[id] = task
    }

    private func stopTicker(for id: UUID) {
        tickers[id]?.cancel()
        tickers.removeValue(forKey: id)
    }
}
