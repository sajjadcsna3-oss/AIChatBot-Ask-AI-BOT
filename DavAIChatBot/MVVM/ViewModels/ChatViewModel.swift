//
//  ChatViewModel.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// ChatViewModel.swift
// Owns chat state + API calls. Views only show messages and call send().

import SwiftUI
import Combine
@MainActor
final class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var isSending = false
    @Published var lastError: String?
    @Published var shouldShowUpgrade = false

    private let appState: AppState
    private let history: HistoryViewModel
    private var currentHistoryID = UUID()
    private var countedCurrentChat = false
    private var responseTask: Task<Void, Never>?

    init(appState: AppState, history: HistoryViewModel) {
        self.appState = appState
        self.history = history
    }

    func newChat() {
        responseTask?.cancel()
        responseTask = nil
        isSending = false
        messages = []
        lastError = nil
        shouldShowUpgrade = false
        currentHistoryID = UUID()
        countedCurrentChat = false
    }

    func send(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }
        guard reserveChatRequest() else { return }
        messages.append(ChatMessage(isUser: true, text: text))
        ask()
    }

    func sendPrompt(_ text: String) { send(text) }

    func regenerate() {
        guard !isSending, messages.contains(where: { $0.isUser }) else { return }
        guard reserveChatRequest() else { return }
        if messages.last?.isUser == false { messages.removeLast() }
        ask()
    }

    private func reserveChatRequest() -> Bool {
        let isPro = PurchaseStore.shared.isPro
        if appState.selectedChatModel.isProOnly && !isPro {
            lastError = "This model is part of Pro. Upgrade to use it, or choose GPT-6 Luna (Free)."
            shouldShowUpgrade = true
            return false
        }
        guard appState.remainingChatRequests(isPro: isPro) > 0 else {
            let limit = appState.dailyChatLimit(isPro: isPro)
            lastError = isPro
                ? "You've used all \(limit) Pro AI requests for today. Your limit resets at midnight."
                : "You've used all \(limit) free chat requests for today. Upgrade to Pro for 25 daily requests."
            shouldShowUpgrade = !isPro
            return false
        }
        guard appState.canUseChatRequest(isPro: isPro) else { return false }
        shouldShowUpgrade = false
        return true
    }

    private func ask() {
        isSending = true
        lastError = nil
        let history = messages
        let requestID = currentHistoryID
        let language = appState.appLanguage.rawValue
        let isPro = PurchaseStore.shared.isPro
        let modelID = appState.selectedChatModelID
        responseTask = Task {
            do {
                let languagePrompt = "Reply in \(language) unless the user explicitly asks for another language."
                let reply = try await ChatAPIService.reply(
                    history: history,
                    systemPrompt: languagePrompt,
                    modelID: modelID,
                    maxTokens: isPro ? 1200 : 800,
                    contextLimit: isPro ? 40 : 20
                )
                guard !Task.isCancelled, currentHistoryID == requestID else { return }
                messages.append(ChatMessage(isUser: false, text: reply))
                if !countedCurrentChat {
                    appState.totalChats += 1
                    countedCurrentChat = true
                }
                if appState.saveHistory {
                    self.history.save(id: currentHistoryID,
                                      title: messages.first(where: { $0.isUser })?.text ?? "Chat",
                                      source: "Chat", detail: reply, messages: messages)
                }
            } catch {
                guard !Task.isCancelled, currentHistoryID == requestID else { return }
                lastError = error.localizedDescription
                shouldShowUpgrade = false
            }
            isSending = false
        }
    }
}
