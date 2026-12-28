//
//  ChatMessage.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// ChatMessage.swift
// One chat bubble. Plain data only.

import Foundation

struct ChatMessage: Identifiable, Equatable, Codable {
    let id: UUID
    let isUser: Bool
    let text: String

    init(id: UUID = UUID(), isUser: Bool, text: String) {
        self.id = id
        self.isUser = isUser
        self.text = text
    }
}
