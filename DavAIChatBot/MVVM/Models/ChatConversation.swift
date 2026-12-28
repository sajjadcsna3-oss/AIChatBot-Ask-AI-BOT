//
//  ChatConversation.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// ChatConversation.swift
// One full conversation (used by History). Plain data only.

import Foundation

struct ChatConversation: Identifiable {
    let id = UUID()
    let title: String
    let date: Date
    let source: String
    var messages: [ChatMessage]
}
