import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

/// Spotify 登入：Authorization Code + PKCE，不需要 client secret。
/// Client ID 由使用者在 App 設定畫面貼上，存在 UserDefaults，不寫死在程式裡。
/// Redirect URI 固定為 carplaylyrics://callback，需在 Spotify Developer 後台登記。
@MainActor
final class SpotifyAuth: NSObject, ObservableObject {
    static let redirectURI = "carplaylyrics://callback"
    static let scopes = "user-read-currently-playing user-read-playback-state"

    @Published var clientID: String {
        didSet { UserDefaults.standard.set(clientID, forKey: Keys.clientID) }
    }
    @Published private(set) var isLoggedIn: Bool = false
    @Published var statusMessage: String = ""

    private var accessToken: String?
    private var refreshToken: String?
    private var tokenExpiry: Date = .distantPast
    private var webSession: ASWebAuthenticationSession?

    private enum Keys {
        static let clientID = "spotify.clientID"
        static let accessToken = "spotify.accessToken"
        static let refreshToken = "spotify.refreshToken"
        static let tokenExpiry = "spotify.tokenExpiry"
    }

    override init() {
        self.clientID = UserDefaults.standard.string(forKey: Keys.clientID) ?? ""
        super.init()
        // 自用版：token 存 UserDefaults（非 Keychain），README 有註明風險。
        accessToken = UserDefaults.standard.string(forKey: Keys.accessToken)
        refreshToken = UserDefaults.standard.string(forKey: Keys.refreshToken)
        let expiry = UserDefaults.standard.double(forKey: Keys.tokenExpiry)
        tokenExpiry = expiry > 0 ? Date(timeIntervalSince1970: expiry) : .distantPast
        isLoggedIn = refreshToken != nil
    }

    // MARK: - 登入 / 登出

    func login() {
        let trimmed = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            statusMessage = "請先貼上 Spotify Client ID（設定教學見 README）。"
            return
        }
        let verifier = Self.randomCodeVerifier()
        let challenge = Self.codeChallenge(for: verifier)
        let state = UUID().uuidString

        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: trimmed),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "scope", value: Self.scopes),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
        ]
        guard let url = components.url else {
            statusMessage = "登入網址組裝失敗，請檢查 Client ID。"
            return
        }

        let session = ASWebAuthenticationSession(
            url: url,
            callbackURLScheme: "carplaylyrics"
        ) { [weak self] callbackURL, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.statusMessage = "登入取消或失敗：\(error.localizedDescription)"
                    return
                }
                guard let callbackURL,
                      let items = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems,
                      let code = items.first(where: { $0.name == "code" })?.value else {
                    self.statusMessage = "登入回呼沒有授權碼，請確認 Spotify 後台的 Redirect URI 是 \(Self.redirectURI)。"
                    return
                }
                let returnedState = items.first(where: { $0.name == "state" })?.value
                guard returnedState == state else {
                    self.statusMessage = "登入狀態驗證失敗，請重新登入。"
                    return
                }
                await self.exchangeCode(code, verifier: verifier)
            }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        webSession = session
        if !session.start() {
            statusMessage = "無法開啟登入頁面，請稍後再試。"
        }
    }

    func logout() {
        accessToken = nil
        refreshToken = nil
        tokenExpiry = .distantPast
        isLoggedIn = false
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: Keys.accessToken)
        defaults.removeObject(forKey: Keys.refreshToken)
        defaults.removeObject(forKey: Keys.tokenExpiry)
        statusMessage = "已登出 Spotify。"
    }

    // MARK: - Token

    /// 取得有效 access token；快過期時自動用 refresh token 換新。
    func validAccessToken() async -> String? {
        if let accessToken, Date() < tokenExpiry.addingTimeInterval(-60) {
            return accessToken
        }
        guard await refreshAccessToken() else { return nil }
        return accessToken
    }

    private func exchangeCode(_ code: String, verifier: String) async {
        let body = [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
            "client_id": clientID.trimmingCharacters(in: .whitespacesAndNewlines),
            "code_verifier": verifier,
        ]
        if await postToken(body: body) {
            statusMessage = "Spotify 登入成功。"
        }
    }

    @discardableResult
    private func refreshAccessToken() async -> Bool {
        guard let refreshToken else {
            isLoggedIn = false
            return false
        }
        let body = [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": clientID.trimmingCharacters(in: .whitespacesAndNewlines),
        ]
        return await postToken(body: body)
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let expiresIn: Int
        let refreshToken: String?

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case expiresIn = "expires_in"
            case refreshToken = "refresh_token"
        }
    }

    private func postToken(body: [String: String]) async -> Bool {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
            .map { "\(Self.formEncode($0.key))=\(Self.formEncode($0.value))" }
            .joined(separator: "&")
            .data(using: .utf8)
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                let text = String(data: data, encoding: .utf8) ?? ""
                statusMessage = "Spotify token 交換失敗（HTTP \((response as? HTTPURLResponse)?.statusCode ?? -1)）：\(text.prefix(200))"
                return false
            }
            let token = try JSONDecoder().decode(TokenResponse.self, from: data)
            accessToken = token.accessToken
            tokenExpiry = Date().addingTimeInterval(TimeInterval(token.expiresIn))
            if let newRefresh = token.refreshToken {
                refreshToken = newRefresh
            }
            isLoggedIn = refreshToken != nil
            let defaults = UserDefaults.standard
            defaults.set(accessToken, forKey: Keys.accessToken)
            defaults.set(refreshToken, forKey: Keys.refreshToken)
            defaults.set(tokenExpiry.timeIntervalSince1970, forKey: Keys.tokenExpiry)
            return true
        } catch {
            statusMessage = "Spotify 連線失敗：\(error.localizedDescription)"
            return false
        }
    }

    // MARK: - PKCE 工具

    private static func randomCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncodedString()
    }

    private static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64URLEncodedString()
    }

    private static func formEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}

extension SpotifyAuth: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
