//
//  CachedAsyncImage.swift
//  PrismMusic
//
//  Drop-in replacement for AsyncImage. AsyncImage keeps no cache and gives up
//  for good when a list row scrolls away mid-load, so covers in long lists
//  often stayed empty. Here downloads are shared between rows, kept in memory
//  and in a disk URL cache, retried twice, and finish even if the row that
//  asked for them is gone.
//

import SwiftUI
import UIKit

@MainActor
final class ImagePipeline {
    static let shared = ImagePipeline()

    private let memory = NSCache<NSURL, UIImage>()
    private var inFlight: [URL: Task<Data?, Never>] = [:]
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 24 * 1024 * 1024, diskCapacity: 300 * 1024 * 1024)
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 25
        config.httpMaximumConnectionsPerHost = 6
        session = URLSession(configuration: config)
        memory.countLimit = 400
    }

    func cachedImage(for url: URL) -> UIImage? {
        memory.object(forKey: url as NSURL)
    }

    func image(for url: URL) async -> UIImage? {
        if let hit = memory.object(forKey: url as NSURL) { return hit }
        let task: Task<Data?, Never>
        if let running = inFlight[url] {
            task = running
        } else {
            let session = self.session
            task = Task { await Self.download(url, session: session) }
            inFlight[url] = task
        }
        let data = await task.value
        inFlight[url] = nil
        if let hit = memory.object(forKey: url as NSURL) { return hit }
        guard let data, let image = UIImage(data: data) else { return nil }
        memory.setObject(image, forKey: url as NSURL)
        return image
    }

    /// Up to three attempts; a missing image (4xx) is not retried.
    private nonisolated static func download(_ url: URL, session: URLSession) async -> Data? {
        if url.isFileURL { return try? Data(contentsOf: url) }
        for attempt in 0..<3 {
            do {
                let (data, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse {
                    if (400..<500).contains(http.statusCode) { return nil }
                    if !(200..<300).contains(http.statusCode) { throw URLError(.badServerResponse) }
                }
                return data
            } catch {
                if attempt == 2 { return nil }
                try? await Task.sleep(for: .milliseconds(500 * (attempt + 1)))
            }
        }
        return nil
    }
}

/// Same call shape as `AsyncImage(url:) { phase in … }`.
struct CachedAsyncImage<Content: View>: View {
    private let url: URL?
    private let content: (AsyncImagePhase) -> Content
    @State private var phase: AsyncImagePhase
    @State private var loadedURL: URL?

    init(url: URL?, @ViewBuilder content: @escaping (AsyncImagePhase) -> Content) {
        self.url = url
        self.content = content
        // Rows that come back on screen show their cover at once instead of flashing.
        if let url, let cached = ImagePipeline.shared.cachedImage(for: url) {
            _phase = State(initialValue: .success(Image(uiImage: cached)))
            _loadedURL = State(initialValue: url)
        } else {
            _phase = State(initialValue: .empty)
            _loadedURL = State(initialValue: nil)
        }
    }

    var body: some View {
        content(phase)
            .task(id: url) { await load() }
    }

    private func load() async {
        guard let url else {
            phase = .empty
            loadedURL = nil
            return
        }
        if loadedURL == url, case .success = phase { return }
        if let cached = ImagePipeline.shared.cachedImage(for: url) {
            phase = .success(Image(uiImage: cached))
            loadedURL = url
            return
        }
        if loadedURL != url { phase = .empty }
        if let image = await ImagePipeline.shared.image(for: url) {
            withAnimation(.easeOut(duration: 0.2)) {
                phase = .success(Image(uiImage: image))
            }
            loadedURL = url
        } else if !Task.isCancelled {
            phase = .failure(URLError(.cannotDecodeContentData))
        }
    }
}
