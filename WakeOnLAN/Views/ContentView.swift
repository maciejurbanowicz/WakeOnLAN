import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: MachineStore

    // Sheet state: nil = no sheet; .new = add sheet; .edit(m) = edit sheet.
    @State private var editorTarget: EditorTarget?

    // Delete confirmation state.
    @State private var pendingDelete: Machine?

    // Alerts.
    @State private var errorMessage: String?
    @State private var infoMessage: String?

    private enum EditorTarget: Identifiable {
        case new
        case edit(Machine)

        var id: String {
            switch self {
            case .new: return "new"
            case .edit(let m): return "edit-\(m.id.uuidString)"
            }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.machines.isEmpty {
                    emptyState
                } else {
                    machineList
                }
            }
            .navigationTitle("Wake on LAN")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editorTarget = .new
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .help("Add a machine")
                }
            }
            .sheet(item: $editorTarget) { target in
                switch target {
                case .new:
                    MachineEditorView { new in
                        store.add(new)
                    }
                case .edit(let machine):
                    MachineEditorView(existing: machine) { updated in
                        store.update(updated)
                    }
                }
            }
            .alert("Delete machine?",
                   isPresented: Binding(
                       get: { pendingDelete != nil },
                       set: { if !$0 { pendingDelete = nil } }
                   ),
                   presenting: pendingDelete) { machine in
                Button("Delete", role: .destructive) {
                    store.remove(id: machine.id)
                    pendingDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    pendingDelete = nil
                }
            } message: { machine in
                Text("\"\(machine.name)\" will be removed from the list.")
            }
            .alert("Error",
                   isPresented: Binding(
                       get: { errorMessage != nil },
                       set: { if !$0 { errorMessage = nil } }
                   ),
                   presenting: errorMessage) { _ in
                Button("OK") { errorMessage = nil }
            } message: { msg in
                Text(msg)
            }
            .alert("Magic packet sent",
                   isPresented: Binding(
                       get: { infoMessage != nil },
                       set: { if !$0 { infoMessage = nil } }
                   ),
                   presenting: infoMessage) { _ in
                Button("OK") { infoMessage = nil }
            } message: { msg in
                Text(msg)
            }
            .frame(minWidth: 560, minHeight: 360)
        }
    }

    private var machineList: some View {
        List {
            ForEach(store.machines) { machine in
                MachineRowView(
                    machine: machine,
                    onWake: { await wake(machine) },
                    onEdit: { editorTarget = .edit(machine) },
                    onDelete: { pendingDelete = machine }
                )
            }
            .onDelete(perform: store.remove)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "power")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("No machines yet")
                .font(.title3)
            Text("Add one with the + button in the toolbar.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func wake(_ machine: Machine) async {
        let result = await store.wake(machine)
        switch result {
        case .success:
            infoMessage = "Magic packet sent to \(machine.name)."
        case .failure(let err):
            errorMessage = err.localizedDescription
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(MachineStore())
}
