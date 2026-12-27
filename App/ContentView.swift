import SwiftUI

struct ContentView: View {
    @ObservedObject var auth: SpotifyAuth
    @ObservedObject var liveActivity: LiveActivityManager
    @StateObject private var monitor: PlaybackMonitor

    init(auth: SpotifyAuth, liveActivity: LiveActivityManager) {
        self.auth = auth
        self.liveActivity = liveActivity
        _monitor = StateObject(wrappedValue: PlaybackMonitor(auth: auth, liveActivity: liveActivity))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    nowPlayingSection
                    lyricsSection
                    controlSection
                    fontSection
                    spotifySection
                    hintSection
                }
                .padding()
            }
            .navigationTitle("車用歌詞")
        }
    }

    // MARK: - 目前歌曲

    private var nowPlayingSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("目前歌曲").font(.headline)
            if let track = monitor.nowPlaying {
                Text(track.title).font(.title3).bold()
                Text(track.artist).foregroundStyle(.secondary)
                Text(track.isPlaying ? "播放中" : "已暫停")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("尚未讀到播放內容").foregroundStyle(.secondary)
                Text("先在 Spotify 播一首歌，再按「開始監測」。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var lyricsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("歌詞").font(.headline)
            Text(monitor.currentLine.isEmpty ? "—" : monitor.currentLine)
                .font(.title2).bold()
            if !monitor.nextLine.isEmpty {
                Text(monitor.nextLine).foregroundStyle(.secondary)
            }
            Text(monitor.statusMessage)
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - 控制

    private var controlSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("控制").font(.headline)
            HStack {
                Button(monitor.isMonitoring ? "停止監測" : "開始監測") {
                    if monitor.isMonitoring { monitor.stop() } else { monitor.start() }
                }
                .buttonStyle(.borderedProminent)

                Button(liveActivity.isActive ? "停止即時動態" : "開始即時動態") {
                    if liveActivity.isActive {
                        monitor.stopLiveActivity()
                    } else {
                        if !monitor.isMonitoring { monitor.start() }
                        monitor.startLiveActivity()
                    }
                }
                .buttonStyle(.bordered)
            }
            if !liveActivity.statusMessage.isEmpty {
                Text(liveActivity.statusMessage)
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    @State private var fontSize: Double = SharedStore.fontSize

    private var fontSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("歌詞字體大小").font(.headline)
            Picker("字體大小", selection: $fontSize) {
                Text("小").tag(15.0)
                Text("中").tag(17.0)
                Text("大").tag(20.0)
                Text("特大").tag(23.0)
            }
            .pickerStyle(.segmented)
            .onChange(of: fontSize) { _, v in SharedStore.fontSize = v }
            Text("預覽：You'll be the prince and I'll be the princess")
                .font(.system(size: fontSize, weight: .semibold))
            Text("調整後下一句歌詞生效；CarPlay 小工具可能要等下次更新。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: - Spotify 設定

    private var spotifySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Spotify 設定").font(.headline)
            Text("貼上你自己在 developer.spotify.com 建立的 App 的 Client ID（教學見 README）。Redirect URI 請登記：\(SpotifyAuth.redirectURI)")
                .font(.caption).foregroundStyle(.secondary)
            TextField("Spotify Client ID", text: $auth.clientID)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            HStack {
                if auth.isLoggedIn {
                    Label("已登入 Spotify", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Spacer()
                    Button("登出", role: .destructive) { auth.logout() }
                } else {
                    Button("登入 Spotify") { auth.login() }
                        .buttonStyle(.borderedProminent)
                }
            }
            if !auth.statusMessage.isEmpty {
                Text(auth.statusMessage)
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var hintSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("上車前檢查").font(.headline)
            Text("1. iPhone 需 iOS 26，CarPlay 才會顯示即時動態與小工具。")
            Text("2. 設定 → 車用歌詞 → 即時動態：開啟，並打開「更頻繁更新」，歌詞才不會停住。")
            Text("3. 出發前先開始監測與即時動態，再連 CarPlay；歌詞會出現在車機儀表板。")
            Text("4. 開車請勿盯著歌詞看，副駕或停車時再看。")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
