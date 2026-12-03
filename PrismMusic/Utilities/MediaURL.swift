//
//  MediaURL.swift
//  PrismMusic
//
//  Turns the image URLs the API sends into URLs the app can load.
//
//  Covers come in several shapes: absolute URLs, server paths
//  ("/api/music/artwork?url=…" for proxied covers, "/uploads/…" for uploaded
//  ones), protocol-relative "//host/…" and Yandex templates
//  ("avatars.yandex.net/get-music-content/…/%%") without a scheme. Server
//  paths and templates used to end up as URLs without a host, so those covers
//  never loaded.
//

import Foundation

enum MediaURL {
    /// Size put into Yandex "%%" templates.
    static let yandexSize = "400x400"

    /// Image CDNs that are blocked or slow in some regions. The server proxies
    /// them, same list as lib/proxy-cover.ts on the web.
    private static let proxiedHostSuffixes = ["sndcdn.com", "ytimg.com", "ggpht.com", "googleusercontent.com"]

    /// Characters left as they are in a query value, like encodeURIComponent.
    private static let queryValueAllowed = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    /// Parses a raw value from the API. Server paths stay relative here and get
    /// the host in `resolve`, so a server switch in Settings also applies to
    /// tracks saved earlier.
    static func parse(_ raw: String?) -> URL? {
        guard var value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        value = value.replacingOccurrences(of: "\\", with: "/")
        value = value.replacingOccurrences(of: "%%", with: yandexSize)
        if value.hasPrefix("//") {
            value = "https:" + value
        } else if !value.hasPrefix("/"), !value.contains("://"), !value.hasPrefix("data:"),
                  let firstPart = value.split(separator: "/").first, firstPart.contains(".") {
            value = "https://" + value
        }
        return URL(string: value)
    }

    /// URL to load: server paths go to the server picked in Settings,
    /// SoundCloud and YouTube images go through the server's cover proxy.
    static func resolve(_ url: URL?) -> URL? {
        guard let url else { return nil }
        if url.isFileURL || url.scheme == "data" { return url }
        guard url.scheme != nil, let host = url.host?.lowercased() else {
            var path = url.absoluteString
            if path.hasPrefix("//") { return URL(string: "https:" + path) }
            if !path.hasPrefix("/") { path = "/" + path }
            return URL(string: backendBase() + path)
        }
        if proxiedHostSuffixes.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
            let encoded = url.absoluteString.addingPercentEncoding(withAllowedCharacters: queryValueAllowed) ?? ""
            return URL(string: backendBase() + "/api/music/artwork?url=" + encoded)
        }
        return url
    }

    /// `parse` and `resolve` in one step, for avatars and banners.
    static func resolve(string raw: String?) -> URL? {
        resolve(parse(raw))
    }

    /// Selected server without a trailing slash. Read from UserDefaults so it
    /// works off the main actor too.
    static func backendBase() -> String {
        let stored = UserDefaults.standard.string(forKey: "prism.backendURL")?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var base = stored.isEmpty ? APIConfig.defaultBackendURL : stored
        while base.hasSuffix("/") { base.removeLast() }
        return base
    }
}
