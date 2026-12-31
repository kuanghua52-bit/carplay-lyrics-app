import ActivityKit
import SwiftUI
import WidgetKit

/// 歌詞 Live Activity：鎖定畫面、動態島，以及 iOS 26 CarPlay 儀表板都會顯示。
///
/// 關鍵：CarPlay 只認 `.small` supplemental activity family。
/// 沒宣告 supplementalActivityFamilies 時，CarPlay 會退回顯示動態島的
/// compact leading/trailing（圖示＋.caption2 小字一行），App 內的字體
/// 大小設定完全不會套用到車機——這就是「選了特大還是一樣小」的原因。
struct LyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsActivityAttributes.self) { context in
            LyricsActivityView(state: context.state)
                .activityBackgroundTint(Color.black.opacity(0.85))
                .activitySystemActionForegroundColor(Color.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "music.note")
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(context.state.currentLine)
                            .font(.headline)
                            .lineLimit(2)
                        if !context.state.nextLine.isEmpty {
                            Text(context.state.nextLine)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(context.state.trackTitle) — \(context.state.artistName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } compactLeading: {
                Image(systemName: "music.note")
            } compactTrailing: {
                Text(context.state.currentLine)
                    .font(.caption2)
                    .lineLimit(1)
            } minimal: {
                Image(systemName: "music.note")
            }
        }
        // iOS 18+：.small 是 Apple Watch Smart Stack 與 iOS 26 CarPlay 的版面；
        // 宣告後 CarPlay 改顯示下面的 LyricsActivityView，字體設定才生效。
        .supplementalActivityFamilies([.small, .medium])
    }
}

/// 鎖定畫面 / CarPlay 共用版面。依 activityFamily 調整：
/// .small（CarPlay）：只留小標題＋置中大字歌詞，空間全部給歌詞。
/// .medium（鎖定畫面）：標題、目前歌詞、下一句。
struct LyricsActivityView: View {
    @Environment(\.activityFamily) private var activityFamily
    let state: LyricsActivityAttributes.ContentState

    var body: some View {
        if activityFamily == .small {
            VStack(spacing: 2) {
                Text(state.trackTitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(state.currentLine)
                    .font(.system(size: state.fontSize, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.45)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: state.isPlaying ? "music.note" : "pause.circle")
                    Text(state.trackTitle)
                        .font(.caption).bold()
                        .lineLimit(1)
                    Text(state.artistName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(state.currentLine)
                    .font(.system(size: state.fontSize, weight: .semibold))
                    .lineLimit(3)
                    .minimumScaleFactor(0.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !state.nextLine.isEmpty {
                    Text(state.nextLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
        }
    }
}
