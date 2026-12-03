//
//  Wave.swift
//  PrismMusic
//
//  "Моя волна": the endless station from /api/music/wave, the same one the
//  web app plays. Settings and the feedback payload live here, playback in
//  AudioPlayer.
//

import Foundation

/// Mood, character and language of the account's wave. Same values as the web
/// (components/music/my-wave-card.tsx).
struct WaveSettings: Codable, Equatable, Sendable {
    var mood: Mood = .all
    var diversity: Diversity = .balanced
    var language: Language = .any

    enum Mood: String, Codable, CaseIterable, Identifiable, Sendable {
        case all, active, fun, calm, sad
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: "Любое"
            case .active: "Бодрое"
            case .fun: "Весёлое"
            case .calm: "Спокойное"
            case .sad: "Грустное"
            }
        }
        var systemImage: String {
            switch self {
            case .all: "waveform"
            case .active: "bolt"
            case .fun: "sun.max"
            case .calm: "leaf"
            case .sad: "moon"
            }
        }
    }

    enum Diversity: String, Codable, CaseIterable, Identifiable, Sendable {
        case balanced = "default", favorite, discover, popular
        var id: String { rawValue }
        var label: String {
            switch self {
            case .balanced: "Сбалансированное"
            case .favorite: "Любимое"
            case .discover: "Незнакомое"
            case .popular: "Популярное"
            }
        }
    }

    enum Language: String, Codable, CaseIterable, Identifiable, Sendable {
        case any
        case russian
        case foreign = "not-russian"
        case instrumental = "without-words"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .any: "Любой"
            case .russian: "Русский"
            case .foreign: "Иностранный"
            case .instrumental: "Без слов"
            }
        }
    }

    private static let key = "prism.waveSettings"

    static func load() -> WaveSettings {
        guard let data = UserDefaults.standard.data(forKey: key),
              let settings = try? JSONDecoder().decode(WaveSettings.self, from: data) else {
            return WaveSettings()
        }
        return settings
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}

/// Body of `POST /api/music/wave/feedback`. With a Yandex token the server
/// passes it on to Yandex, so the next batches follow skips and likes.
struct WaveFeedback: Encodable, Sendable {
    let type: String
    var trackId: String? = nil
    var totalPlayedSeconds: Double? = nil
    var batchId: String? = nil
    var radioSessionId: String? = nil
    var station: String? = nil

    /// Station of a wave by track: "track:<id>" for a Yandex seed, "none" for
    /// other sources (the server skips those), nil for the account's wave.
    static func station(for seed: Track?) -> String? {
        guard let seed else { return nil }
        let raw = seed.id.hasPrefix("yandex:") ? String(seed.id.dropFirst("yandex:".count)) : seed.id
        let id = raw.split(separator: ":").first.map(String.init) ?? raw
        return seed.source == .yandex && !id.isEmpty && id.allSatisfy(\.isNumber) ? "track:\(id)" : "none"
    }
}

/// One batch of the wave.
struct WaveBatchResponse: Decodable, Sendable {
    let tracks: [Track]
    let batchId: String?
    let radioSessionId: String?

    private enum CodingKeys: String, CodingKey { case tracks, batchId, radioSessionId }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // One malformed track must not cost the whole batch.
        let items = (try? container.decode([FailableTrack].self, forKey: .tracks)) ?? []
        tracks = items.compactMap(\.track)
        batchId = try? container.decode(String.self, forKey: .batchId)
        radioSessionId = try? container.decode(String.self, forKey: .radioSessionId)
    }

    private struct FailableTrack: Decodable {
        let track: Track?
        init(from decoder: Decoder) throws {
            track = try? Track(from: decoder)
        }
    }
}

struct WaveFeedbackResponse: Decodable, Sendable {
    let success: Bool?
}
