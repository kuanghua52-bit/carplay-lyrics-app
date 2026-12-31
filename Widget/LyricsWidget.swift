import SwiftUI
import WidgetKit

/// systemSmall 小工具：顯示 App Group 共享的目前歌詞。
/// 注意：小工具更新受系統額度限制，無法逐句即時同步；
/// 車上即時顯示請以 Live Activity 為主，小工具是輔助。
struct LyricsEntry: TimelineEntry {
    let date: Date
    let trackTitle: String
    let currentLine: String
    let nextLine: String
    let hasData: Bool
}

struct LyricsProvider: TimelineProvider {
    func placeholder(in context: Context) -> LyricsEntry {
        LyricsEntry(date: Date(), trackTitle: "車用歌詞",
                    currentLine: "開始播放後顯示歌詞", nextLine: "", hasData: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (LyricsEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LyricsEntry>) -> Void) {
        let next = Calendar.current.date(byAdding: .minute, value: 5, to: Date()) ?? Date()
        completion(Timeline(entries: [entry()], policy: .after(next)))
    }

    private func entry() -> LyricsEntry {
        if let snapshot = SharedStore.load() {
            return LyricsEntry(
                date: Date(),
                trackTitle: snapshot.trackTitle,
                currentLine: snapshot.currentLine.isEmpty ? "等待歌詞…" : snapshot.currentLine,
                nextLine: snapshot.nextLine,
                hasData: true
            )
        }
        return LyricsEntry(
            date: Date(),
            trackTitle: "車用歌詞",
            currentLine: "尚無共享資料",
            nextLine: "開啟 App 開始監測；若一直如此，可能是免費簽名不支援 App Group，請改用即時動態",
            hasData: false
        )
    }
}

struct LyricsWidgetView: View {
    @Environment(\.widgetFamily) private var widgetFamily
    var entry: LyricsEntry

    var body: some View {
        // systemSmall 也是 CarPlay 小工具版面：只留小標題＋置中大字歌詞。
        if widgetFamily == .systemSmall {
            VStack(spacing: 2) {
                Text(entry.trackTitle)
                    .font(.caption2).bold()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(entry.currentLine)
                    .font(.system(size: SharedStore.fontSize, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .minimumScaleFactor(0.45)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .containerBackground(Color(.secondarySystemBackground), for: .widget)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "music.note")
                    Text(entry.trackTitle)
                        .font(.caption2).bold()
                        .lineLimit(1)
                }
                Text(entry.currentLine)
                    .font(.system(size: SharedStore.fontSize, weight: .semibold))
                    .lineLimit(3)
                    .minimumScaleFactor(0.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !entry.nextLine.isEmpty {
                    Text(entry.nextLine)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(Color(.secondarySystemBackground), for: .widget)
        }
    }
}

struct LyricsWidget: Widget {
    let kind = "LyricsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LyricsProvider()) { entry in
            LyricsWidgetView(entry: entry)
        }
        .configurationDisplayName("車用歌詞")
        .description("顯示目前播放歌曲的歌詞（即時顯示以即時動態為主）")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
