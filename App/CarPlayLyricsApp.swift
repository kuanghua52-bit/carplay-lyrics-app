import SwiftUI

@main
struct CarPlayLyricsApp: App {
    @StateObject private var auth = SpotifyAuth()
    @StateObject private var liveActivity = LiveActivityManager()

    var body: some Scene {
        WindowGroup {
            ContentView(auth: auth, liveActivity: liveActivity)
        }
    }
}
