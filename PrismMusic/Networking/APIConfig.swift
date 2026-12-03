//
//  APIConfig.swift
//  PrismMusic
//
//  The servers the app can talk to. The user picks one in Settings.
//

import Foundation

enum APIConfig {
    struct Server: Identifiable, Hashable {
        let id: String
        let label: String
        let url: String

        var host: String { URL(string: url)?.host ?? url }
    }

    static let main = Server(id: "main", label: "Основной", url: "https://pm.standrise.net")
    static let beta = Server(id: "beta", label: "Бета", url: "https://prismmusic.onrender.com")
    static let servers = [main, beta]

    /// Server used until the user picks another one.
    static let defaultBackendURL = main.url

    /// Kept for the request loop, which tries each entry once.
    static var hosts: [String] { servers.map(\.url) }

    /// The known server behind a URL, nil for a custom address.
    static func server(for url: String) -> Server? {
        let clean = url.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return servers.first { $0.url == clean }
    }

    /// Request timeout for all API calls in seconds.
    static let timeoutSeconds: TimeInterval = 20

    /// Max bytes of body to log to console for failed requests.
    static let errorBodyLogLimit = 2_048
}
