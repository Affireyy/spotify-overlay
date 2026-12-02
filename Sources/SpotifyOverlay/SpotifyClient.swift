import AppKit
import CryptoKit
import Foundation
import Network
import Security

struct SpotifyPlayback: Decodable {
    struct Track: Decodable {
        struct Artist: Decodable { let name: String }
        struct Album: Decodable {
            struct Image: Decodable { let url: URL }
            let images: [Image]
        }
        struct ExternalURLs: Decodable { let spotify: URL? }
        let name: String
        let artists: [Artist]
        let album: Album
        let duration_ms: Int
        let external_urls: ExternalURLs
    }
    let item: Track?
    let progress_ms: Int?
    let is_playing: Bool

    func progress(at date: Date, sampledAt: Date) -> Int {
        guard let item else { return 0 }
        let advance = is_playing ? max(0, Int(date.timeIntervalSince(sampledAt) * 1000)) : 0
        return min(max(0, item.duration_ms), max(0, progress_ms ?? 0) + advance)
    }
}

@MainActor
final class SpotifyClient {
    static let shared = SpotifyClient()
    static let changed = Notification.Name("SpotifyPlaybackChanged")
    static let redirectURI = "http://127.0.0.1:43821/callback"

    private(set) var playback: SpotifyPlayback?
    private(set) var artwork: NSImage?
    private(set) var sampledAt = Date()
    private(set) var status = "Connect Spotify from the menu"
    private var accessToken: String?
    private var tokenExpiry = Date.distantPast
    private var listener: NWListener?
    private var verifier: String?
    private var state: String?
    private var loginTimeout: Timer?
    private var pollTimer: Timer?
    private var polling = false
    private var artworkURL: URL?
    private var generation = 0
    private var nextPollAt = Date.distantPast

    var clientID: String {
        get { UserDefaults.standard.string(forKey: "spotifyClientID") ?? "" }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "spotifyClientID") }
    }

    func start() {
        guard !clientID.isEmpty else { return }
        do {
            if try readRefreshToken() != nil {
                beginPolling()
            }
        } catch {
            setStatus(error.localizedDescription)
        }
    }

    func connect(clientID: String) {
        let id = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else {
            setStatus("Enter a Spotify Client ID first.")
            return
        }
        guard disconnect() else { return }
        self.clientID = id
        do {
            let verifier = try randomString()
            let state = try randomString()
            self.verifier = verifier
            self.state = state
            let parameters = NWParameters.tcp
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 43821)
            let listener = try NWListener(using: parameters)
            self.listener = listener
            listener.stateUpdateHandler = { [weak self] listenerState in
                Task { @MainActor in
                    guard let self, self.listener === listener else { return }
                    switch listenerState {
                    case .ready:
                        self.openAuthorizationPage(verifier: verifier, state: state)
                    case .failed(let error):
                        self.stopLogin()
                        self.setStatus("Spotify login listener failed: \(error.localizedDescription)")
                    default: break
                    }
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                connection.start(queue: .main)
                Task { @MainActor in self?.receiveCallback(connection, data: Data()) }
            }
            listener.start(queue: .main)
            loginTimeout = Timer.scheduledTimer(withTimeInterval: 180, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    self?.stopLogin()
                    self?.setStatus("Spotify login timed out. Try connecting again.")
                }
            }
            setStatus("Waiting for Spotify authorization...")
        } catch {
            stopLogin()
            setStatus("Could not start Spotify login: \(error.localizedDescription)")
        }
    }

    private func receiveCallback(_ connection: NWConnection, data: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192 - data.count) { [weak self] chunk, _, complete, error in
            Task { @MainActor in
                guard let self else { connection.cancel(); return }
                let request = data + (chunk ?? Data())
                if request.range(of: Data("\r\n\r\n".utf8)) != nil {
                    self.handleCallback(data: request, error: error, connection: connection)
                } else if error != nil || complete || request.count >= 8192 {
                    self.respond(connection, message: "Invalid authorization callback.")
                } else {
                    self.receiveCallback(connection, data: request)
                }
            }
        }
    }

    @discardableResult
    func disconnect() -> Bool {
        generation += 1
        stopLogin()
        pollTimer?.invalidate()
        pollTimer = nil
        accessToken = nil
        tokenExpiry = .distantPast
        playback = nil
        artwork = nil
        artworkURL = nil
        do {
            try deleteRefreshToken()
            setStatus("Connect Spotify from the menu")
            return true
        } catch {
            setStatus(error.localizedDescription)
            return false
        }
    }

    private func openAuthorizationPage(verifier: String, state: String) {
        var url = URLComponents(string: "https://accounts.spotify.com/authorize")!
        url.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "scope", value: "user-read-currently-playing"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: base64URL(Data(SHA256.hash(data: Data(verifier.utf8)))))
        ]
        guard let address = url.url, NSWorkspace.shared.open(address) else {
            stopLogin()
            setStatus("Could not open the Spotify authorization page.")
            return
        }
    }

    private func handleCallback(data: Data?, error: NWError?, connection: NWConnection) {
        guard error == nil, let data, let request = String(data: data, encoding: .utf8),
              let firstLine = request.components(separatedBy: "\r\n").first,
              firstLine.hasPrefix("GET "),
              let target = firstLine.split(separator: " ").dropFirst().first,
              let url = URLComponents(string: "http://127.0.0.1\(target)"),
              url.path == "/callback",
              let state, url.queryItems?.first(where: { $0.name == "state" })?.value == state else {
            respond(connection, message: "Invalid authorization callback.")
            return
        }
        if let reason = url.queryItems?.first(where: { $0.name == "error" })?.value {
            respond(connection, message: "Spotify authorization was denied. You can close this window.")
            stopLogin()
            setStatus("Spotify authorization failed: \(reason)")
            return
        }
        guard let code = url.queryItems?.first(where: { $0.name == "code" })?.value,
              let verifier else {
            respond(connection, message: "Missing authorization code.")
            return
        }
        respond(connection, message: "Authorization received. You can return to Spotify Overlay.")
        stopLogin()
        let currentGeneration = generation
        Task {
            do {
                let token = try await requestToken([
                    "grant_type": "authorization_code", "code": code,
                    "redirect_uri": Self.redirectURI, "client_id": clientID,
                    "code_verifier": verifier
                ])
                guard currentGeneration == generation else { return }
                guard let refresh = token.refresh_token else { throw SpotifyError.message("Spotify did not return a refresh token.") }
                try saveRefreshToken(refresh)
                apply(token)
                beginPolling()
            } catch {
                guard currentGeneration == generation else { return }
                setStatus("Spotify login failed: \(error.localizedDescription)")
            }
        }
    }

    private func respond(_ connection: NWConnection, message: String) {
        let body = Data(message.utf8)
        let headers = "HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
        connection.send(content: Data(headers.utf8) + body, completion: .contentProcessed { _ in connection.cancel() })
    }

    private func stopLogin() {
        listener?.cancel()
        listener = nil
        loginTimeout?.invalidate()
        loginTimeout = nil
        verifier = nil
        state = nil
    }

    private func beginPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.poll() }
        }
        Task { await poll() }
    }

    private func poll() async {
        guard !polling, Date() >= nextPollAt else { return }
        polling = true
        defer { polling = false }
        let currentGeneration = generation
        do {
            if accessToken == nil || tokenExpiry <= Date() {
                guard let refresh = try readRefreshToken() else { throw SpotifyError.message("Connect Spotify from the menu.") }
                let token = try await requestToken([
                    "grant_type": "refresh_token", "refresh_token": refresh, "client_id": clientID
                ])
                guard currentGeneration == generation else { return }
                if let newRefresh = token.refresh_token { try saveRefreshToken(newRefresh) }
                apply(token)
            }
            guard let accessToken else { throw SpotifyError.message("Spotify access token is missing.") }
            var request = URLRequest(url: URL(string: "https://api.spotify.com/v1/me/player/currently-playing")!)
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard currentGeneration == generation else { return }
            guard let response = response as? HTTPURLResponse else { throw SpotifyError.message("Invalid Spotify response.") }
            if response.statusCode == 204 {
                playback = nil
                artwork = nil
                artworkURL = nil
                setStatus("Nothing is currently playing.")
                return
            }
            if response.statusCode == 401 {
                self.accessToken = nil
                tokenExpiry = .distantPast
                throw SpotifyError.message("Spotify session expired; retrying.")
            }
            if response.statusCode == 429 {
                let retry = Double(response.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 30
                nextPollAt = Date().addingTimeInterval(max(5, retry))
                throw SpotifyError.message("Spotify rate limit reached; retrying later.")
            }
            guard response.statusCode == 200 else {
                throw SpotifyError.message("Spotify returned HTTP \(response.statusCode). Check your account and app permissions.")
            }
            let result = try JSONDecoder().decode(SpotifyPlayback.self, from: data)
            playback = result
            sampledAt = Date()
            setStatus(result.item == nil ? "No track available." : "Connected to Spotify")
            let newArtworkURL = result.item?.album.images.last?.url
            if newArtworkURL != artworkURL {
                artwork = nil
                artworkURL = newArtworkURL
                if let newArtworkURL {
                    let (imageData, imageResponse) = try await URLSession.shared.data(from: newArtworkURL)
                    guard currentGeneration == generation, artworkURL == newArtworkURL else { return }
                    guard (imageResponse as? HTTPURLResponse)?.statusCode == 200,
                          let image = NSImage(data: imageData) else {
                        artworkURL = nil
                        throw SpotifyError.message("Could not load Spotify album artwork.")
                    }
                    artwork = image
                    notify()
                }
            }
        } catch {
            guard currentGeneration == generation else { return }
            playback = nil
            artwork = nil
            artworkURL = nil
            setStatus(error.localizedDescription)
        }
    }

    private struct Token: Decodable {
        let access_token: String
        let expires_in: Int
        let refresh_token: String?
    }

    private func requestToken(_ parameters: [String: String]) async throws -> Token {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var components = URLComponents()
        components.queryItems = parameters.map { URLQueryItem(name: $0.key, value: $0.value) }
        request.httpBody = components.percentEncodedQuery?.data(using: .utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw SpotifyError.message("Token request failed (HTTP \(code)). Check the Client ID and redirect URI.")
        }
        return try JSONDecoder().decode(Token.self, from: data)
    }

    private func apply(_ token: Token) {
        accessToken = token.access_token
        tokenExpiry = Date().addingTimeInterval(TimeInterval(max(0, token.expires_in - 60)))
    }

    private func randomString() throws -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            throw SpotifyError.message("Could not generate secure random values.")
        }
        return base64URL(Data(bytes))
    }

    private func base64URL(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    private var keychainQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.affireyy.spotify-overlay",
         kSecAttrAccount as String: "spotify-refresh-token"]
    }

    private func readRefreshToken() throws -> String? {
        var query = keychainQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data, let value = String(data: data, encoding: .utf8) else {
            throw SpotifyError.message("Could not read the Spotify token from Keychain (error \(status)).")
        }
        return value
    }

    private func saveRefreshToken(_ token: String) throws {
        let data = Data(token.utf8)
        let status = SecItemUpdate(keychainQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var query = keychainQuery
            query[kSecValueData as String] = data
            let addStatus = SecItemAdd(query as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw SpotifyError.message("Could not save the Spotify token to Keychain (error \(addStatus)).")
            }
        } else if status != errSecSuccess {
            throw SpotifyError.message("Could not update the Spotify token in Keychain (error \(status)).")
        }
    }

    private func deleteRefreshToken() throws {
        let status = SecItemDelete(keychainQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw SpotifyError.message("Could not remove the Spotify token from Keychain (error \(status)).")
        }
    }

    private func setStatus(_ message: String) {
        status = message
        notify()
    }

    private func notify() {
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }
}

enum SpotifyError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}
