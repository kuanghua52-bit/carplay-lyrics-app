import ActivityKit
import Foundation

/// Live Activity 的資料定義，主 App 與 Widget Extension 共用。
struct LyricsActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var trackTitle: String
        var artistName: String
        var currentLine: String
        var nextLine: String
        var isPlaying: Bool
        var fontSize: Double = 17
    }

    /// 建立時固定、不隨更新改變的識別字串。
    var sessionID: String
}
