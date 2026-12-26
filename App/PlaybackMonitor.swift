import Foundation
import WidgetKit

/// 輪詢 Spotify 目前播放狀態（約每 4 秒），本機每 0.25 秒插值進度，
/// 歌詞行變化時更新 Live Activity 與小工具共享資料。
@MainActor
final class PlaybackMonitor: ObservableObject {
    @Published private(set) var nowPlaying: NowPlaying?
    @Published private(set) var currentLine = ""
    @Published private(set) var nextLine = ""
    @Published private(set) var statusMessage = "尚未開始監測。"
    @Published private(set) var isMonitoring = false

    private let auth: SpotifyAuth
    private let liveActivity: LiveActivityManager

    private var pollTask: Task<Void, Never>?
    private var tickTask: Task<Void, Never>?
    private var lyricLines: [LyricLine] = []
    private var lyricsTrackID: String?
    private var lyricsFetchTask: Task<Void, Never>?
    private var lastLineIndex = Int.min
    private var lastWidgetReload = Date.distantPast

    init(auth: SpotifyAuth, liveActivity: LiveActivityManager) {
        self.auth = auth
        self.liveActivity = liveActivity
    }

    func start() {
        guard !isMonitoring else { return }
        isMonitoring = true
        statusMessage = "監測中：每 4 秒向 Spotify 確認播放狀態。"
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.pollOnce()
                try? await Task.sleep(nanoseconds: 4_000_000_000)
            }
        }
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        tickTask?.cancel()
        lyricsFetchTask?.cancel()
        pollTask = nil
        tickTask = nil
        isMonitoring = false
        statusMessage = "已停止監測。"
    }

    /// 開始 Live Activity（用目前狀態當初始內容）。
    func startLiveActivity() {
        liveActivity.start(initialState: currentContentState())
    }

    func stopLiveActivity() {
        liveActivity.stop()
    }

    // MARK: - 輪詢

    private func pollOnce() async {
        guard let token = await auth.validAccessToken() else {
            statusMessage = "尚未登入 Spotify，或登入已失效，請重新登入。"
            return
        }
        do {
            let result = try await SpotifyAPI.currentlyPlaying(accessToken: token)
            handle(result)
        } catch SpotifyAPIError.unauthorized {
            statusMessage = "Spotify 授權失效（401），請登出後重新登入。"
        } catch SpotifyAPIError.rateLimited(let retryAfter) {
            statusMessage = "Spotify 要求稍等（429），\(retryAfter) 秒後再試。"
            try? await Task.sleep(nanoseconds: UInt64(max(retryAfter, 1)) * 1_000_000_000)
        } catch {
            statusMessage = "讀取播放狀態失敗：\(error.localizedDescription)，會自動重試。"
        }
    }

    private func handle(_ result: NowPlaying?) {
        guard let result else {
            nowPlaying = nil
            currentLine = ""
            nextLine = ""
            statusMessage = "Spotify 目前沒有播放內容，先播一首歌吧。"
            pushToLiveActivity()
            return
        }
        let trackChanged = result.trackID != nowPlaying?.trackID
        nowPlaying = result
        if trackChanged {
            lastLineIndex = Int.min
            fetchLyrics(for: result)
        }
        tick()
    }

    private func fetchLyrics(for track: NowPlaying) {
        lyricsFetchTask?.cancel()
        lyricLines = []
        lyricsTrackID = track.trackID
        currentLine = "歌詞載入中…"
        nextLine = ""
        statusMessage = "正在向 LRCLIB 抓「\(track.title)」的同步歌詞…"
        lyricsFetchTask = Task { [weak self] in
            let lines = await LyricsService.fetchSyncedLyrics(
                track: track.title,
                artist: track.artist,
                album: track.album,
                durationSeconds: track.durationMs / 1000
            )
            guard let self, !Task.isCancelled, self.lyricsTrackID == track.trackID else { return }
            if let lines {
                self.lyricLines = lines
                self.statusMessage = "已抓到同步歌詞（\(lines.count) 行）。"
            } else {
                self.lyricLines = []
                self.currentLine = "這首歌在 LRCLIB 抓不到同步歌詞"
                self.nextLine = "華語歌曲覆蓋不完整，換一首試試"
                self.statusMessage = "LRCLIB 沒有這首歌的同步歌詞（華語歌常見）。"
            }
            self.lastLineIndex = Int.min
            self.tick()
        }
    }

    // MARK: - 進度插值與歌詞行

    private func tick() {
        guard let track = nowPlaying else { return }
        if !lyricLines.isEmpty {
            let result = LyricsService.currentAndNext(
                lines: lyricLines, at: track.interpolatedPosition
            )
            if result.index != lastLineIndex {
                lastLineIndex = result.index
                currentLine = result.current
                nextLine = result.next
                pushToLiveActivity()
                saveSharedAndReloadWidget()
            }
        } else {
            // 還沒抓到歌詞時，至少把歌名送上 Live Activity。
            pushToLiveActivity()
        }
    }

    private func currentContentState() -> LyricsActivityAttributes.ContentState {
        LyricsActivityAttributes.ContentState(
            trackTitle: nowPlaying?.title ?? "尚未播放",
            artistName: nowPlaying?.artist ?? "",
            currentLine: currentLine.isEmpty ? "等待歌詞…" : currentLine,
            nextLine: nextLine,
            isPlaying: nowPlaying?.isPlaying ?? false
        )
    }

    private func pushToLiveActivity() {
        liveActivity.update(state: currentContentState())
    }

    private func saveSharedAndReloadWidget() {
        guard let track = nowPlaying else { return }
        SharedStore.save(
            trackTitle: track.title,
            artistName: track.artist,
            currentLine: currentLine,
            nextLine: nextLine
        )
        // 小工具重新整理有系統額度，節流到最快 30 秒一次；即時顯示以 Live Activity 為主。
        if Date().timeIntervalSince(lastWidgetReload) > 30 {
            lastWidgetReload = Date()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
