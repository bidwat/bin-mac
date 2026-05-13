import Foundation

@Observable
@MainActor
final class AppState {
    var onboardingComplete: Bool = UserDefaults.standard.bool(forKey: "bin.onboardingComplete") {
        didSet { UserDefaults.standard.set(onboardingComplete, forKey: "bin.onboardingComplete") }
    }

    var items: [BinItem] = []
    var collections: [BinCollection] = []
    var digestItems: [DigestItem] = []
    var memoryEntries: [MemoryEntry] = []
    var autoReminders: Bool = false
    var autoEvents: Bool = true
    var collectionFilter: ItemType? = nil

    var isLoadingFeed: Bool = false
    var feedCursor: String? = nil

    func loadAll() async {
        await loadFeed(refresh: true)
        await loadCollections()
    }

    // MARK: - Feed

    func loadFeed(refresh: Bool = false) async {
        isLoadingFeed = true
        if refresh { feedCursor = nil }
        do {
            let (fetched, cursor) = try await APIService.shared.fetchItems(cursor: refresh ? nil : feedCursor)
            if refresh || feedCursor == nil {
                items = fetched          // always replace on refresh, even if empty
            } else {
                items.append(contentsOf: fetched)
            }
            feedCursor = cursor
        } catch {
            // Keep existing items on failure
        }
        isLoadingFeed = false
    }

    func loadFeedThrows(refresh: Bool = false) async throws {
        isLoadingFeed = true
        if refresh { feedCursor = nil }
        defer { isLoadingFeed = false }
        let (fetched, cursor) = try await APIService.shared.fetchItems(cursor: refresh ? nil : feedCursor)
        if refresh || feedCursor == nil {
            items = fetched              // always replace on refresh, even if empty
        } else {
            items.append(contentsOf: fetched)
        }
        feedCursor = cursor
    }

    func loadMoreFeed() async {
        guard feedCursor != nil else { return }
        await loadFeed()
    }

    // MARK: - Capture: text

    func addTextItem(_ text: String) {
        let tempId = UUID()
        let pending = BinItem(
            id: tempId, rawText: text, cleanedText: text,
            type: .note, actionability: .eventually,
            entities: [], createdAt: Date(), images: [],
            isProcessing: true, resurfacingScore: 0.5
        )
        items.insert(pending, at: 0)
        Task {
            do {
                let real = try await APIService.shared.createTextItem(text)
                if let idx = items.firstIndex(where: { $0.id == tempId }) {
                    items[idx] = real
                }
                // Surface reminder sheet if backend classified it as reminder
                if real.type == .reminder {
                    reminderItem = real
                }
            } catch {
                items.removeAll { $0.id == tempId }
            }
        }
    }

    // Set by addTextItem when a reminder is detected; consumed by FeedView
    var reminderItem: BinItem? = nil

    // MARK: - Capture: voice

    func addVoiceItem(audioData: Data, mimeType: String = "audio/m4a") {
        let tempId = UUID()
        let pending = BinItem(
            id: tempId, rawText: "Processing voice note…",
            cleanedText: "Processing voice note…",
            type: .note, actionability: .eventually,
            entities: [], createdAt: Date(), images: [],
            isProcessing: true, resurfacingScore: 0.5
        )
        items.insert(pending, at: 0)
        Task {
            do {
                let real = try await APIService.shared.createVoiceItem(audioData: audioData, mimeType: mimeType)
                if let idx = items.firstIndex(where: { $0.id == tempId }) {
                    items[idx] = real
                }
            } catch {
                items.removeAll { $0.id == tempId }
            }
        }
    }

    // MARK: - Capture: image

    func addImageItem(imageData: Data, mimeType: String = "image/jpeg") {
        let tempId = UUID()
        let pending = BinItem(
            id: tempId, rawText: "Processing image…",
            cleanedText: "Processing image…",
            type: .note, actionability: .eventually,
            entities: [], createdAt: Date(), images: [],
            isProcessing: true, resurfacingScore: 0.5
        )
        items.insert(pending, at: 0)
        Task {
            do {
                let real = try await APIService.shared.createImageItem(imageData: imageData, mimeType: mimeType)
                if let idx = items.firstIndex(where: { $0.id == tempId }) {
                    items[idx] = real
                }
            } catch {
                items.removeAll { $0.id == tempId }
            }
        }
    }

    // MARK: - Collections

    func loadCollections() async {
        do {
            collections = try await APIService.shared.fetchCollections()
        } catch {}
    }

    // MARK: - Memory

    func loadMemory() async {
        do {
            memoryEntries = try await APIService.shared.fetchMemory()
        } catch {}
    }

    func removeMemoryEntry(_ entry: MemoryEntry) {
        memoryEntries.removeAll { $0.id == entry.id }
        Task { try? await APIService.shared.deleteMemoryEntry(id: entry.id) }
    }

    // MARK: - Digest

    func loadDigest() async {
        do {
            let fetched = try await APIService.shared.fetchDigest()
            if let digest = fetched, let items = digest.actionItems, !items.isEmpty {
                digestItems = items.map { entry in
                    let itemId = entry.itemIds?.first.flatMap { UUID(uuidString: $0) }
                    return DigestItem(id: UUID(), type: .task, actionability: .now,
                               cleanedText: entry.text, reason: "Resurfaced by Bin", score: 0.8,
                               itemId: itemId)
                }
            }
        } catch {}
    }

    func dismissDigestItem(_ item: DigestItem) {
        digestItems.removeAll { $0.id == item.id }
    }
}
