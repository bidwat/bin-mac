import Foundation

// All requests go to the Next.js backend (Config.apiBaseURL).
// Auth token is read from AuthService; set BIN_API_BASE_URL in your .xcconfig.
@MainActor
final class APIService {
    static let shared = APIService()
    private let base = Config.apiBaseURL
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private func request(_ path: String, method: String = "GET", body: Data? = nil) async throws -> Data {
        guard let url = URL(string: base.absoluteString + path) else { throw APIError.serverError(0) }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = AuthService.shared.accessToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = body
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            throw APIError.unauthorized
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIError.serverError(http.statusCode)
        }
        return data
    }

    // MARK: - Feed

    func fetchItems(type: ItemType? = nil, cursor: String? = nil, limit: Int = 30) async throws -> (items: [BinItem], nextCursor: String?) {
        var path = "/api/items?limit=\(limit)"
        if let t = type { path += "&type=\(t.rawValue.lowercased())" }
        if let c = cursor { path += "&cursor=\(c)" }
        let data = try await request(path)
        let result = try decoder.decode(ItemsResponse.self, from: data)
        return (result.items.map(\.asBinItem), result.nextCursor)
    }

    func createTextItem(_ text: String) async throws -> BinItem {
        let body = try JSONEncoder().encode(["text": text])
        let data = try await request("/api/items", method: "POST", body: body)
        let result = try decoder.decode(ItemResponse.self, from: data)
        return result.item.asBinItem
    }

    func createVoiceItem(audioData: Data, mimeType: String = "audio/m4a") async throws -> BinItem {
        var req = URLRequest(url: base.appendingPathComponent("/api/items/voice"))
        req.httpMethod = "POST"
        if let token = AuthService.shared.accessToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let boundary = "BinBoundary\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = multipartBody(field: "audio", filename: "recording.m4a",
                                     mimeType: mimeType, data: audioData, boundary: boundary)
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode == 401 { throw APIError.unauthorized }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIError.serverError(http.statusCode)
        }
        let result = try decoder.decode(ItemResponse.self, from: data)
        return result.item.asBinItem
    }

    func createImageItem(imageData: Data, mimeType: String = "image/jpeg") async throws -> BinItem {
        var req = URLRequest(url: base.appendingPathComponent("/api/items/image"))
        req.httpMethod = "POST"
        if let token = AuthService.shared.accessToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let boundary = "BinBoundary\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        let ext = mimeType == "image/png" ? "png" : mimeType == "image/webp" ? "webp" : "jpg"
        req.httpBody = multipartBody(field: "image", filename: "photo.\(ext)",
                                     mimeType: mimeType, data: imageData, boundary: boundary)
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode == 401 { throw APIError.unauthorized }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIError.serverError(http.statusCode)
        }
        let result = try decoder.decode(ItemResponse.self, from: data)
        return result.item.asBinItem
    }

    func createURLItem(_ url: URL) async throws -> BinItem {
        let body = try JSONEncoder().encode(["url": url.absoluteString])
        let data = try await request("/api/items/url", method: "POST", body: body)
        let result = try decoder.decode(ItemResponse.self, from: data)
        return result.item.asBinItem
    }

    func updateItem(id: UUID, patch: [String: String]) async throws {
        let body = try JSONEncoder().encode(patch)
        _ = try await request("/api/items/\(id.uuidString)", method: "PATCH", body: body)
    }

    func deleteItem(id: UUID) async throws {
        _ = try await request("/api/items/\(id.uuidString)", method: "DELETE")
    }

    // MARK: - Search

    func search(_ query: String) async throws -> [BinItem] {
        let body = try JSONEncoder().encode(["query": query])
        let data = try await request("/api/search", method: "POST", body: body)
        let result = try decoder.decode(SearchResponse.self, from: data)
        return result.results.map { $0.item.asBinItem }
    }

    func fetchRecentSearches() async throws -> [String] {
        let data = try await request("/api/search/recent")
        let result = try decoder.decode(RecentSearchesResponse.self, from: data)
        return result.recent
    }

    // MARK: - Digest

    func fetchDigest() async throws -> DigestResponse? {
        let data = try await request("/api/digest/latest")
        return try decoder.decode(DigestResponseWrapper.self, from: data).digest
    }

    // MARK: - Memory

    func fetchMemory() async throws -> [MemoryEntry] {
        let data = try await request("/api/memory")
        let result = try decoder.decode(MemoryResponse.self, from: data)
        return result.memories.map(\.asMemoryEntry)
    }

    func deleteMemoryEntry(id: UUID) async throws {
        _ = try await request("/api/memory/\(id.uuidString)", method: "DELETE")
    }

    // MARK: - Collections (clusters)

    func fetchCollections() async throws -> [BinCollection] {
        let data = try await request("/api/clusters")
        let result = try decoder.decode(ClustersResponse.self, from: data)
        // Build top-level collections with sub-collection IDs
        let all = result.clusters
        return all.filter { $0.parentClusterId == nil }.map { cluster in
            let subs = all.filter { $0.parentClusterId == cluster.id }.map { $0.label }
            return BinCollection(id: cluster.id, label: cluster.label,
                                 count: cluster.memberCount,
                                 type: ItemType(apiValue: cluster.typeScope ?? "") ?? .idea,
                                 subCollections: subs)
        }
    }

    // MARK: - Onboarding

    func submitOnboardingAnswer(questionIndex: Int, answer: String) async throws {
        let body = try JSONEncoder().encode(OnboardingAnswerRequest(questionIndex: questionIndex, answer: answer))
        _ = try await request("/api/onboarding/answer", method: "POST", body: body)
    }

    // MARK: - Clarifying questions

    func fetchPendingQuestions() async throws -> [DigestQuestion] {
        let data = try await request("/api/questions/pending")
        let result = try decoder.decode(QuestionsResponse.self, from: data)
        return result.questions.compactMap(\.asDigestQuestion)
    }

    func answerQuestion(id: UUID, answer: String) async throws {
        let body = try JSONEncoder().encode(["answer": answer])
        _ = try await request("/api/questions/\(id.uuidString)/answer", method: "POST", body: body)
    }

    func dismissQuestion(id: UUID) async throws {
        _ = try await request("/api/questions/\(id.uuidString)/dismiss", method: "POST")
    }

    // MARK: - User profile

    func updateProfile(autoReminders: Bool? = nil, autoEvents: Bool? = nil, timezone: String? = nil) async throws {
        var patch: [String: Any] = [:]
        if let v = autoReminders { patch["auto_create_reminders"] = v }
        if let v = autoEvents { patch["auto_create_events"] = v }
        if let v = timezone { patch["timezone"] = v }
        let body = try JSONSerialization.data(withJSONObject: patch)
        _ = try await request("/api/users/profile", method: "PATCH", body: body)
    }

    // MARK: - Multipart helper

    private func multipartBody(field: String, filename: String, mimeType: String,
                                data: Data, boundary: String) -> Data {
        var body = Data()
        let crlf = "\r\n"
        body.append("--\(boundary)\(crlf)".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"\(field)\"; filename=\"\(filename)\"\(crlf)".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\(crlf)\(crlf)".data(using: .utf8)!)
        body.append(data)
        body.append("\(crlf)--\(boundary)--\(crlf)".data(using: .utf8)!)
        return body
    }
}

// MARK: - Response models (API ↔ app model mapping)

private struct ItemsResponse: Decodable {
    let items: [APIItem]
    let nextCursor: String?
}
private struct ItemResponse: Decodable {
    let item: APIItem
}
private struct SearchResponse: Decodable {
    struct Result: Decodable { let item: APIItem }
    let results: [Result]
}
private struct RecentSearchesResponse: Decodable {
    let recent: [String]
}
private struct DigestResponseWrapper: Decodable {
    let digest: DigestResponse?
}
private struct MemoryResponse: Decodable {
    let memories: [APIMemory]
}
private struct ClustersResponse: Decodable {
    let clusters: [APICluster]
}
private struct QuestionsResponse: Decodable {
    let questions: [APIQuestion]
}
private struct OnboardingAnswerRequest: Encodable {
    let questionIndex: Int
    let answer: String
    enum CodingKeys: String, CodingKey {
        case questionIndex = "question_index"
        case answer
    }
}

private struct APIItem: Decodable {
    let id: String
    let rawInput: String
    let cleanedText: String?
    let type: String?
    let actionability: String?
    let entities: [String: String]?
    let resurfacingScore: Double?
    let createdAt: String?
    let reminderAt: String?
    let clusterIds: [String]?

    var asBinItem: BinItem {
        BinItem(
            id: UUID(uuidString: id) ?? UUID(),
            rawText: rawInput,
            cleanedText: cleanedText,
            type: ItemType(apiValue: type ?? "") ?? .note,
            actionability: Actionability(rawValue: (actionability ?? "eventually").uppercased()) ?? .eventually,
            entities: entities.map { Array($0.values) } ?? [],
            createdAt: ISO8601DateFormatter().date(from: createdAt ?? "") ?? Date(),
            images: imageAttachments,
            isProcessing: false,
            resurfacingScore: resurfacingScore ?? 0.5,
            reminderDate: reminderAt.flatMap { ISO8601DateFormatter().date(from: $0) }
        )
    }

    private var imageAttachments: [ImageAttachment] {
        guard let url = entities?["attachment_url"],
              let imageURL = URL(string: url) else { return [] }
        return [ImageAttachment(id: UUID(), url: imageURL, label: "attachment",
                                aspect: "landscape", paletteIndex: 0)]
    }
}

private struct APIMemory: Decodable {
    let id: String
    let statement: String
    let confidenceScore: Double
    let source: String
    let createdAt: String?

    var asMemoryEntry: MemoryEntry {
        MemoryEntry(id: UUID(uuidString: id) ?? UUID(),
                    statement: statement,
                    confidence: confidenceScore,
                    source: source,
                    age: ageString)
    }

    private var ageString: String {
        guard let dateStr = createdAt,
              let date = ISO8601DateFormatter().date(from: dateStr) else { return "" }
        let diff = Date().timeIntervalSince(date)
        switch diff {
        case ..<3600:     return "just now"
        case ..<86400:    return "\(Int(diff / 3600))h ago"
        case ..<172800:   return "yesterday"
        default:          return "\(Int(diff / 86400)) days ago"
        }
    }
}

private struct APICluster: Decodable {
    let id: String
    let label: String
    let memberCount: Int
    let typeScope: String?
    let parentClusterId: String?
}

private struct APIQuestion: Decodable {
    let id: String
    let question: String
    let item: APIItem?

    var asDigestQuestion: DigestQuestion? {
        guard let item else { return nil }
        return DigestQuestion(id: UUID(uuidString: id) ?? UUID(),
                              itemRef: item.asBinItem,
                              question: question,
                              options: [])
    }
}

struct DigestResponse: Decodable {
    struct DigestEntry: Decodable {
        let text: String
        let itemIds: [String]?
    }
    let summary: String?
    let actionItems: [DigestEntry]?
    let followUps: [DigestEntry]?
    let insights: [DigestEntry]?
    let nudges: [DigestEntry]?
}

enum APIError: Error {
    case unauthorized
    case serverError(Int)
    case decodingFailed
}
