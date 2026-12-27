import SwiftUI

struct MachineRowView: View {
    let machine: Machine
    let onWake: () async -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            statusIndicator
                .frame(width: 16, height: 16)

            VStack(alignment: .leading, spacing: 2) {
                Text(machine.name)
                    .font(.headline)
                Text("\(machine.macAddress)  \u{2022}  \(machine.host)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Wake") {
                Task { await onWake() }
            }
            .buttonStyle(.borderedProminent)
            .help("Send a Wake-on-LAN magic packet")

            Button {
                onEdit()
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .help("Edit")

            Button(role: .destructive) {
                onDelete()
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.red)
            .help("Delete")
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Send Wake-on-LAN") {
                Task { await onWake() }
            }
            Button("Edit...") { onEdit() }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
    }

    @ViewBuilder
    private var statusIndicator: some View {
        switch machine.status {
        case .online:
            Circle()
                .fill(.green)
                .help("Online")
        case .offline:
            Circle()
                .fill(.red)
                .help("Offline / no ping reply")
        case .checking:
            ProgressView()
                .controlSize(.small)
        case .unknown:
            Circle()
                .fill(.gray)
                .help("Status unknown")
        }
    }
}
