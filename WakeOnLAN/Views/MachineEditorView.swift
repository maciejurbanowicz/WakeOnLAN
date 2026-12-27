import SwiftUI

/// Sheet used for both adding a new machine and editing an existing one.
/// If `existing` is nil, the sheet is in "add" mode; otherwise "edit" mode.
struct MachineEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let existing: Machine?
    var onSave: (Machine) -> Void

    @State private var name: String
    @State private var mac: String
    @State private var host: String
    @State private var broadcast: String
    @State private var port: String
    @State private var validationError: String?

    init(existing: Machine? = nil, onSave: @escaping (Machine) -> Void) {
        self.existing = existing
        self.onSave = onSave
        _name = State(initialValue: existing?.name ?? "")
        _mac = State(initialValue: existing?.macAddress ?? "")
        _host = State(initialValue: existing?.host ?? "")
        _broadcast = State(initialValue: existing?.broadcastAddress ?? "255.255.255.255")
        _port = State(initialValue: String(existing?.port ?? 9))
    }

    private var isEditing: Bool { existing != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(isEditing ? "Edit machine" : "Add machine")
                .font(.title2)
                .bold()

            Form {
                TextField("Name", text: $name)
                    .textFieldStyle(.roundedBorder)
                TextField("MAC address (AA:BB:CC:DD:EE:FF)", text: $mac)
                    .textFieldStyle(.roundedBorder)
                TextField("Host or IP (for ping)", text: $host)
                    .textFieldStyle(.roundedBorder)
                TextField("Broadcast address", text: $broadcast)
                    .textFieldStyle(.roundedBorder)
                TextField("Port", text: $port)
                    .textFieldStyle(.roundedBorder)
            }

            if let err = validationError {
                Text(err)
                    .foregroundStyle(.red)
                    .font(.caption)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isEditing ? "Save" : "Add") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func save() {
        // .whitespacesAndNewlines so pasted values with a trailing newline work.
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBroadcast = broadcast.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPort = port.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            validationError = "Name is required."
            return
        }
        guard let macBytes = WakeOnLANService.parseMAC(mac) else {
            validationError = "Invalid MAC address."
            return
        }
        guard !trimmedHost.isEmpty else {
            validationError = "Host/IP is required for status ping."
            return
        }
        guard Self.isValidHost(trimmedHost) else {
            validationError = "Host must be an IP address or hostname (letters, digits, dots, hyphens)."
            return
        }
        let broadcastAddress = trimmedBroadcast.isEmpty ? "255.255.255.255" : trimmedBroadcast
        guard Self.isValidHost(broadcastAddress) else {
            validationError = "Broadcast must be an IPv4 address (e.g. 192.168.1.255) or hostname."
            return
        }
        guard let portNum = UInt16(trimmedPort), portNum > 0 else {
            validationError = "Port must be a number between 1 and 65535."
            return
        }

        let machine = Machine(
            id: existing?.id ?? UUID(),
            name: trimmedName,
            // Store one consistent format whatever the user typed.
            macAddress: WakeOnLANService.formatMAC(macBytes),
            host: trimmedHost,
            broadcastAddress: broadcastAddress,
            port: portNum,
            status: existing?.status ?? .unknown
        )
        onSave(machine)
        dismiss()
    }

    /// Accepts an IPv4 address, an IPv6 address, or a DNS hostname.
    /// Anything made only of digits and dots must be a well-formed IPv4
    /// address, so typos like "192.168.1" or "192.168.1.256" are caught.
    static func isValidHost(_ s: String) -> Bool {
        if s.contains(":") {  // IPv6 literal, optionally with a zone ("%en0")
            let address = s.split(separator: "%", maxSplits: 1).first.map(String.init) ?? s
            var addr = in6_addr()
            return inet_pton(AF_INET6, address, &addr) == 1
        }
        if s.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) {
            var addr = in_addr()
            return inet_pton(AF_INET, s, &addr) == 1
        }
        // Hostname: dot-separated labels of letters, digits, hyphens (and
        // underscores, which some LAN names use), not starting or ending with
        // a hyphen. One trailing dot (fully-qualified form) is allowed.
        let name = s.hasSuffix(".") ? String(s.dropLast()) : s
        let labels = name.split(separator: ".", omittingEmptySubsequences: false)
        return !name.isEmpty && name.count <= 253 && labels.allSatisfy { label in
            !label.isEmpty && label.count <= 63
                && label.first != "-" && label.last != "-"
                && label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
        }
    }
}

#Preview("Add") {
    MachineEditorView { _ in }
}

#Preview("Edit") {
    MachineEditorView(
        existing: Machine(
            name: "Home server",
            macAddress: "AA:BB:CC:DD:EE:FF",
            host: "192.168.1.10"
        )
    ) { _ in }
}
