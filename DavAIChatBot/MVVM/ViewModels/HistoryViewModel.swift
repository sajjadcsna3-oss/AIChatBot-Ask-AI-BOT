import SwiftUI
import Combine
import AppKit
import PDFKit
import UniformTypeIdentifiers

@MainActor
final class HistoryViewModel: ObservableObject {
    @Published private(set) var savedChats: [SavedChat] = []
    @Published var searchText = ""
    @Published private(set) var isSyncing = false
    @Published private(set) var isConnected = false
    @Published var syncError: String?

    private var syncTask: Task<Void, Never>?
    private var isClearing = false
    private var revision = 0
    private var mutationTask: Task<Void, Never>?
    private var pendingClear: Bool {
        get { UserDefaults.standard.bool(forKey: "history_pendingClear") }
        set { UserDefaults.standard.set(newValue, forKey: "history_pendingClear") }
    }

    private var fileURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DavAIChatBot", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("history.json")
    }

    init() {
        if let data = try? Data(contentsOf: fileURL),
           let chats = try? JSONDecoder().decode([SavedChat].self, from: data) {
            savedChats = chats.sorted { $0.date > $1.date }
        }
    }

    var filteredSavedChats: [SavedChat] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return savedChats }
        return savedChats.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.source.localizedCaseInsensitiveContains(query) ||
            $0.detail.localizedCaseInsensitiveContains(query)
        }
    }

    func startSync() {
        guard syncTask == nil else { return }
        syncTask = Task {
            while !Task.isCancelled {
                await refresh()
                if !isConnected {
                    try? await Task.sleep(for: .seconds(5))
                    continue
                }
                do {
                    let changes = try await FirebaseHistoryService.shared.changes()
                    for try await _ in changes {
                        if Task.isCancelled { break }
                        await refresh()
                    }
                } catch {
                    isConnected = false
                    syncError = error.localizedDescription
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    func refresh() async {
        guard !isClearing, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        let expectedRevision = revision
        await mutationTask?.value
        guard !isClearing, expectedRevision == revision else { return }
        do {
            if pendingClear {
                try await FirebaseHistoryService.shared.clear()
                guard expectedRevision == revision else { return }
                pendingClear = false
            }
            let remote = try await FirebaseHistoryService.shared.fetch()
            guard !isClearing, expectedRevision == revision else { return }
            let remoteByID = Dictionary(uniqueKeysWithValues: remote.map { ($0.id, $0) })
            let localNewer = savedChats.filter { local in
                guard let server = remoteByID[local.id] else { return true }
                return local.date > server.date
            }
            var merged = remoteByID
            for chat in localNewer { merged[chat.id] = chat }
            savedChats = merged.values.sorted { $0.date > $1.date }
            persist()
            for chat in localNewer {
                guard !isClearing, expectedRevision == revision else { return }
                enqueueSave(chat)
            }
            isConnected = true
            syncError = nil
        } catch {
            isConnected = false
            syncError = error.localizedDescription
        }
    }

    func save(id: UUID = UUID(), title: String, source: String, detail: String,
              messages: [ChatMessage]? = nil, coin: CoinResult? = nil) {
        let chat = SavedChat(id: id, title: title, date: Date(), source: source,
                             detail: detail, messages: messages, coin: coin)
        revision += 1
        savedChats.removeAll { $0.id == id }
        savedChats.insert(chat, at: 0)
        persist()
        enqueueSave(chat)
    }

    private func enqueueSave(_ chat: SavedChat) {
        let previous = mutationTask
        mutationTask = Task {
            await previous?.value
            guard savedChats.contains(where: { $0.id == chat.id && $0.date == chat.date }) else { return }
            do {
                if pendingClear {
                    try await FirebaseHistoryService.shared.clear()
                    pendingClear = false
                }
                guard savedChats.contains(where: { $0.id == chat.id && $0.date == chat.date }) else { return }
                try await FirebaseHistoryService.shared.save(chat)
                syncError = nil
            } catch { syncError = error.localizedDescription }
        }
    }

    func clearAll() {
        guard !isClearing else { return }
        isClearing = true
        revision += 1
        pendingClear = true
        savedChats = []
        persist()
        let previous = mutationTask
        mutationTask = Task {
            await previous?.value
            do {
                try await FirebaseHistoryService.shared.clear()
                pendingClear = false
                syncError = nil
            } catch { syncError = error.localizedDescription }
            isClearing = false
        }
    }

    func exportAllAsPDF() {
        guard !savedChats.isEmpty else { return }
        let doc = PDFService.makeHistoryPDF(chats: savedChats)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "AIChatbot-History.pdf"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            if !doc.write(to: url) { self.syncError = "Could not save the PDF." }
        }
    }

    private func persist() {
        do { try JSONEncoder().encode(savedChats).write(to: fileURL, options: .atomic) }
        catch { syncError = "Could not save history on this Mac: \(error.localizedDescription)" }
    }
}
