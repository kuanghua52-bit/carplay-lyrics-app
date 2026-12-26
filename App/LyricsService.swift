import Foundation

struct LyricLine: Equatable {
    let time: TimeInterval
    let text: String
}

/// 向 LRCLIB 抓同步歌詞（LRC 格式）並解析時間軸。
/// LRCLIB 免費、免 API key；文件要求帶 User-Agent 識別 App。
enum LyricsService {
    private static let userAgent = "CarPlayLyrics/1.0 (personal use; https://lrclib.net)"

    private struct Record: Decodable {
        let trackName: String?
        let artistName: String?
        let albumName: String?
        let duration: Double?
        let instrumental: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?
    }

    /// 先用精確簽名（歌名+歌手+專輯+秒數）查 /api/get，找不到再用 /api/search。
    /// 回傳同步歌詞行；抓不到或只有純文字歌詞時回傳 nil。
    static func fetchSyncedLyrics(track: String, artist: String,
                                  album: String, durationSeconds: Int) async -> [LyricLine]? {
        if let record = await getRecord(track: track, artist: artist,
                                        album: album, durationSeconds: durationSeconds),
           let lines = parse(record.syncedLyrics), !lines.isEmpty {
            return lines
        }
        if let records = await searchRecords(track: track, artist: artist) {
            // 優先挑秒數接近、且有同步歌詞的紀錄。
            let sorted = records.sorted {
                abs(($0.duration ?? 0) - Double(durationSeconds))
                    < abs(($1.duration ?? 0) - Double(durationSeconds))
            }
            for record in sorted {
                if let lines = parse(record.syncedLyrics), !lines.isEmpty {
                    return lines
                }
            }
        }
        return nil
    }

    private static func getRecord(track: String, artist: String,
                                  album: String, durationSeconds: Int) async -> Record? {
        var components = URLComponents(string: "https://lrclib.net/api/get")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: track),
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "album_name", value: album),
            URLQueryItem(name: "duration", value: String(durationSeconds)),
        ]
        guard let url = components.url else { return nil }
        return await fetch(url, as: Record.self)
    }

    private static func searchRecords(track: String, artist: String) async -> [Record]? {
        var components = URLComponents(string: "https://lrclib.net/api/search")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: track),
            URLQueryItem(name: "artist_name", value: artist),
        ]
        guard let url = components.url else { return nil }
        return await fetch(url, as: [Record].self)
    }

    private static func fetch<T: Decodable>(_ url: URL, as type: T.Type) async -> T? {
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            return nil
        }
    }

    /// 解析 LRC：每行可有多個 [mm:ss.xx] 時間標籤。
    static func parse(_ lrc: String?) -> [LyricLine]? {
        guard let lrc, !lrc.isEmpty else { return nil }
        let pattern = #"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        var lines: [LyricLine] = []
        for rawLine in lrc.components(separatedBy: .newlines) {
            let nsLine = rawLine as NSString
            let matches = regex.matches(in: rawLine, range: NSRange(location: 0, length: nsLine.length))
            guard !matches.isEmpty else { continue }
            let text = regex.stringByReplacingMatches(
                in: rawLine, range: NSRange(location: 0, length: nsLine.length), withTemplate: ""
            ).trimmingCharacters(in: .whitespaces)
            for match in matches {
                let minutes = Double(nsLine.substring(with: match.range(at: 1))) ?? 0
                let seconds = Double(nsLine.substring(with: match.range(at: 2))) ?? 0
                var fraction: Double = 0
                if match.range(at: 3).location != NSNotFound {
                    let digits = nsLine.substring(with: match.range(at: 3))
                    fraction = (Double(digits) ?? 0) / pow(10.0, Double(digits.count))
                }
                lines.append(LyricLine(time: minutes * 60 + seconds + fraction, text: text))
            }
        }
        return lines.sorted { $0.time < $1.time }
    }

    /// 依目前進度找當前句與下一句。
    static func currentAndNext(lines: [LyricLine], at position: TimeInterval)
        -> (current: String, next: String, index: Int) {
        guard !lines.isEmpty else { return ("", "", -1) }
        var index = -1
        for (i, line) in lines.enumerated() {
            if line.time <= position { index = i } else { break }
        }
        if index < 0 {
            return ("♪", lines.first?.text ?? "", -1)
        }
        let current = lines[index].text.isEmpty ? "♪" : lines[index].text
        let next = index + 1 < lines.count ? lines[index + 1].text : ""
        return (current, next, index)
    }
}
