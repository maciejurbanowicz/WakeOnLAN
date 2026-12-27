import SwiftUI

@main
struct WakeOnLANApp: App {
    /// Single source of truth for the machine list. Owned by the app (not by a
    /// window) so there is only ever one copy loading from / saving to
    /// UserDefaults and only one set of ping tickers.
    @StateObject private var store = MachineStore()

    var body: some Scene {
        // `Window` (not `WindowGroup`): one main window only, so ⌘N can't open
        // a second window. Closing it quits the app, which also stops polling.
        Window("Wake on LAN", id: "main") {
            ContentView()
                .environmentObject(store)
        }
        .windowResizability(.contentSize)
    }
}
