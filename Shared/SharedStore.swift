import Foundation

/// 主 App 與小工具之間透過 App Group 共享「目前歌詞」。
/// 若免費簽名不支援 App Group，這裡讀寫會失敗（回傳 nil），
/// 小工具會顯示提示文字，Live Activity 仍可正常運作。
enum SharedStore {
    // 與 project.yml 的 entitlements 一致；改 bundle id 時要一起改。
    static let appGroupID = "group.com.example.carplaylyrics"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    struct Snapshot {
        var trackTitle: String
        var artistName: String
        var currentLine: String
        var nextLine: String
        var updatedAt: Date
    }

    static func save(trackTitle: String, artistName: String,
                     currentLine: String, nextLine: String) {
        guard let defaults else { return }
        defaults.set(trackTitle, forKey: "trackTitle")
        defaults.set(artistName, forKey: "artistName")
        defaults.set(currentLine, forKey: "currentLine")
        defaults.set(nextLine, forKey: "nextLine")
        defaults.set(Date().timeIntervalSince1970, forKey: "updatedAt")
    }

    static var fontSize: Double {
        get { let v = defaults?.double(forKey: "fontSize") ?? 0; return v > 0 ? v : 17 }
        set { defaults?.set(newValue, forKey: "fontSize") }
    }

    static func load() -> Snapshot? {
        guard let defaults,
              let title = defaults.string(forKey: "trackTitle"),
              !title.isEmpty else {
            return nil
        }
        return Snapshot(
            trackTitle: title,
            artistName: defaults.string(forKey: "artistName") ?? "",
            currentLine: defaults.string(forKey: "currentLine") ?? "",
            nextLine: defaults.string(forKey: "nextLine") ?? "",
            updatedAt: Date(timeIntervalSince1970: defaults.double(forKey: "updatedAt"))
        )
    }
}
