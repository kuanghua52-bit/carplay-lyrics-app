import ActivityKit
import Foundation

/// 管理歌詞 Live Activity 的開始 / 更新 / 結束。
/// Live Activity 會同時出現在鎖定畫面、動態島，以及 iOS 26 的 CarPlay 畫面。
@MainActor
final class LiveActivityManager: ObservableObject {
    @Published private(set) var isActive = false
    @Published var statusMessage = ""

    private var activity: Activity<LyricsActivityAttributes>?
    private var lastState: LyricsActivityAttributes.ContentState?

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func start(initialState: LyricsActivityAttributes.ContentState) {
        guard areActivitiesEnabled else {
            statusMessage = "即時動態未開啟：請到「設定 → 車用歌詞 → 即時動態」開啟，並打開「更頻繁更新」。"
            return
        }
        if activity != nil {
            update(state: initialState)
            return
        }
        let attributes = LyricsActivityAttributes(sessionID: UUID().uuidString)
        let content = ActivityContent(state: initialState, staleDate: nil)
        do {
            activity = try Activity.request(attributes: attributes, content: content, pushType: nil)
            isActive = true
            lastState = initialState
            statusMessage = "即時動態已開始，連上 CarPlay 後歌詞會出現在車機畫面。"
        } catch {
            statusMessage = "即時動態啟動失敗：\(error.localizedDescription)"
        }
    }

    func update(state: LyricsActivityAttributes.ContentState) {
        guard let activity, state != lastState else { return }
        lastState = state
        let content = ActivityContent(state: state, staleDate: nil)
        Task {
            await activity.update(content)
        }
    }

    func stop() {
        guard let activity else { return }
        let finalState = lastState ?? LyricsActivityAttributes.ContentState(
            trackTitle: "", artistName: "", currentLine: "已停止", nextLine: "", isPlaying: false
        )
        let content = ActivityContent(state: finalState, staleDate: nil)
        Task {
            await activity.end(content, dismissalPolicy: .immediate)
        }
        self.activity = nil
        isActive = false
        lastState = nil
        statusMessage = "即時動態已停止。"
    }
}
