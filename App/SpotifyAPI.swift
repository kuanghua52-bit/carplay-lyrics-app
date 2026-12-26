import Foundation

struct NowPlaying {
    var trackID: String
    var title: String
    var artist: String
    var album: String
    var durationMs: Int
    var progressMs: Int
    var isPlaying: Bool
    /// 收到這筆資料的本機時間，用來插值推算目前進度。
    var fetchedAt: Date

    /// 以本機時間插值後的目前進度（秒）。
    var interpolatedPosition: TimeInterval {
        var ms = Double(progressMs)
        if isPlaying {
            ms += Date().timeIntervalSince(fetchedAt) * 1000
        }
        return min(max(ms, 0), Double(durationMs)) / 1000
    }
}

enum SpotifyAPIError: Error {
    case unauthorized
    case rateLimited(retryAfter: Int)
    case http(Int)
    case network(String)
}

enum SpotifyAPI {
    private struct CurrentlyPlayingResponse: Decodable {
        let progressMs: Int?
        let isPlaying: Bool
        let item: Item?

        enum CodingKeys: String, CodingKey {
            case progressMs = "progress_ms"
            case isPlaying = "is_playing"
            case item
        }

        struct Item: Decodable {
            let id: String?
            let name: String
            let durationMs: Int
            let artists: [Artist]
            let album: Album

            enum CodingKeys: String, CodingKey {
                case id, name, artists, album
                case durationMs = "duration_ms"
            }
        }
        struct Artist: Decodable { let name: String }
        struct Album: Decodable { let name: String }
    }

    /// GET /v1/me/player/currently-playing
    /// 204 = 目前沒有播放任何內容，回傳 nil。
    static func currentlyPlaying(accessToken: String) async throws -> NowPlaying? {
        var request = URLRequest(
            url: URL(string: "https://api.spotify.com/v1/me/player/currently-playing")!
        )
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 15
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw SpotifyAPIError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyAPIError.network("回應格式異常")
        }
        switch http.statusCode {
        case 200:
            break
        case 204:
            return nil
        case 401:
            throw SpotifyAPIError.unauthorized
        case 429:
            let retry = Int(http.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 10
            throw SpotifyAPIError.rateLimited(retryAfter: retry)
        default:
            throw SpotifyAPIError.http(http.statusCode)
        }
        let decoded = try JSONDecoder().decode(CurrentlyPlayingResponse.self, from: data)
        guard let item = decoded.item else { return nil }
        return NowPlaying(
            trackID: item.id ?? "\(item.name)-\(item.artists.first?.name ?? "")",
            title: item.name,
            artist: item.artists.map(\.name).joined(separator: ", "),
            album: item.album.name,
            durationMs: item.durationMs,
            progressMs: decoded.progressMs ?? 0,
            isPlaying: decoded.isPlaying,
            fetchedAt: Date()
        )
    }
}
