//
//  ChatAPIService.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// ChatAPIService.swift
// Routes chat requests through the Cloudflare AI proxy.

import Foundation

enum ChatAPIService {
    static func reply(
        history: [ChatMessage],
        systemPrompt: String? = nil,
        modelID: String = ChatModel.luna.rawValue,
        maxTokens: Int = 800,
        contextLimit: Int = 20
    ) async throws -> String {
        var messages: [[String: String]] = []
        if let systemPrompt {
            messages.append(["role": "system", "content": systemPrompt])
        }
        for m in history.suffix(max(1, contextLimit)) {
            messages.append(["role": m.isUser ? "user" : "assistant", "content": m.text])
        }
        let (content, tokens, dailyChatRequests) = try await AIProxyService.send([
            "operation": "chat",
            "messages": messages,
            "model": modelID,
            "maxTokens": maxTokens
        ])
        var usage: [String: Any] = ["tokens": tokens]
        if let dailyChatRequests { usage["dailyChatRequests"] = dailyChatRequests }
        NotificationCenter.default.post(name: .apiUsageRecorded, object: nil, userInfo: usage)
        return content
    }

    static func summarize(_ text: String) async throws -> String {
        try PurchaseStore.shared.requireAccess(to: .summarizer)
        let sections = split(text)
        var summaries: [String] = []
        for section in sections {
            summaries.append(try await reply(
                history: [ChatMessage(isUser: true, text: "Summarize this section in short bullet points:\n\n\(section)")],
                systemPrompt: "Summarize only the supplied text. Preserve important facts and numbers.",
                maxTokens: 500
            ))
        }
        if summaries.count == 1 { return summaries[0] }
        return try await summarize(summaries.joined(separator: "\n\n"))
    }

    static func translate(_ text: String, to target: String) async throws -> String {
        try PurchaseStore.shared.requireAccess(to: .translator)
        let targetLanguage = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard TranslationLanguage.all.contains(targetLanguage) else {
            throw ChatError.api("Choose a supported target language.")
        }
        var output: [String] = []
        for section in split(text) {
            output.append(try await reply(
                history: [ChatMessage(isUser: true, text: "Translate the following text into \(targetLanguage). Detect its source language automatically. Preserve meaning, tone, names, numbers, formatting, and line breaks. Return only the translation:\n\n\(section)")],
                systemPrompt: "You are a careful professional multilingual translator. Detect the source language automatically and translate only into the exact requested target language and its standard writing system. For Chinese, follow the requested Simplified or Traditional script. Do not summarize, explain, answer, or add content. Preserve meaning, tone, names, numbers, formatting, and line breaks. Return only the translation.",
                maxTokens: 1600
            ))
        }
        return output.joined(separator: "\n")
    }

    static func fixGrammar(_ text: String) async throws -> String {
        try PurchaseStore.shared.requireAccess(to: .grammarFixer)
        var output: [String] = []
        for section in split(text) {
            output.append(try await reply(
                history: [ChatMessage(isUser: true, text: "Correct grammar, spelling, and punctuation in this text. Keep its original language and preserve its meaning, tone, names, numbers, formatting, and line breaks. Do not translate, summarize, or add ideas. Return only the corrected text:\n\n\(section)")],
                systemPrompt: "You are a careful grammar and writing editor. Correct grammar, spelling, and punctuation while preserving the text's original language, meaning, tone, names, numbers, formatting, and line breaks. Do not translate, summarize, answer, or add ideas. Return only the corrected text.",
                maxTokens: 1600
            ))
        }
        return output.joined()
    }

    static func answer(_ question: String, from document: String) async throws -> String {
        try PurchaseStore.shared.requireAccess(to: .pdfScanner)
        var answers: [String] = []
        for section in split(document) {
            let answer = try await reply(
                history: [ChatMessage(isUser: true, text: question)],
                systemPrompt: "Answer only from this document section. If it does not contain the answer, reply exactly NO_EVIDENCE.\n\n\(section)",
                maxTokens: 500
            )
            if !answer.uppercased().hasPrefix("NO_EVIDENCE") { answers.append(answer) }
        }
        guard !answers.isEmpty else { return "I could not find that information in this PDF." }
        if answers.count == 1 { return answers[0] }
        return try await reply(
            history: [ChatMessage(isUser: true, text: "Question: \(question)\n\nEvidence:\n\(answers.joined(separator: "\n"))")],
            systemPrompt: "Combine the evidence into one concise answer. Do not add facts not in the evidence.",
            maxTokens: 600
        )
    }

    private static func split(_ text: String, size: Int = 6000) -> [String] {
        guard !text.isEmpty else { return [""] }
        var parts: [String] = []
        var start = text.startIndex
        while start < text.endIndex {
            let end = text.index(start, offsetBy: size, limitedBy: text.endIndex) ?? text.endIndex
            parts.append(String(text[start..<end]))
            start = end
        }
        return parts
    }
}
