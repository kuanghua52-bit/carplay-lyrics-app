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

    /// 歌詞字體大小（pt）。選項：小 20 / 中 24 / 大 28 / 特大 34，預設大（28）。
    /// 舊版選項是 15/17/20/23 且 CarPlay 根本沒套用；首次讀取時把舊值
    /// 一次性對應到新級距，避免已選「特大」的使用者升級後字又變小。
    static var fontSize: Double {
        get {
            guard let defaults else { return 28 }
            let v = defaults.double(forKey: "fontSize")
            if !defaults.bool(forKey: "fontSizeV2") {
                let migrated: Double
                switch v {
                case ..<1: migrated = 28      // 從未設定 → 預設大
                case ..<16: migrated = 20     // 舊小 15
                case ..<19: migrated = 24     // 舊中 17
                case ..<22: migrated = 28     // 舊大 20
                default: migrated = 34        // 舊特大 23
                }
                defaults.set(migrated, forKey: "fontSize")
                defaults.set(true, forKey: "fontSizeV2")
                return migrated
            }
            return v > 0 ? v : 28
        }
        set {
            defaults?.set(newValue, forKey: "fontSize")
            defaults?.set(true, forKey: "fontSizeV2")
        }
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
