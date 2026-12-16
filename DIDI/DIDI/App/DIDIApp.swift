import SwiftUI

@main
@MainActor
struct DIDIApp: App {
    @StateObject private var store = AppStore()
    var body: some Scene {
        WindowGroup { HomeView().environmentObject(store) }
    }
}
