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
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedHost = host.trimmingCharacters(in: .whitespaces)
        let trimmedBroadcast = broadcast.trimmingCharacters(in: .whitespaces)

        guard !trimmedName.isEmpty else {
            validationError = "Name is required."
            return
        }
        guard WakeOnLANService.parseMAC(mac) != nil else {
            validationError = "Invalid MAC address."
            return
        }
        guard !trimmedHost.isEmpty else {
            validationError = "Host/IP is required for status ping."
            return
        }
        guard let portNum = UInt16(port) else {
            validationError = "Port must be a number between 0 and 65535."
            return
        }

        let machine = Machine(
            id: existing?.id ?? UUID(),
            name: trimmedName,
            macAddress: mac,
            host: trimmedHost,
            broadcastAddress: trimmedBroadcast.isEmpty ? "255.255.255.255" : trimmedBroadcast,
            port: portNum,
            status: existing?.status ?? .unknown
        )
        onSave(machine)
        dismiss()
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
