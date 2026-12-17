import SwiftUI

@main
struct ClutchRemoteApp: App {
    @StateObject private var client = ClutchClient()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(client)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .onChange(of: phase) { _, now in
                    // The stream drops in the background; pick it back up when you return
                    if now == .active { client.connect() } else if now == .background { client.disconnect() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var client: ClutchClient
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if client.paired { RemoteView() } else { PairView() }
        }
        .onAppear { client.connect() }
    }
}
