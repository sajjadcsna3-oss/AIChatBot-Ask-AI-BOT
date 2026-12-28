//
//  AssistantBubble.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// AssistantBubble.swift
// Left-side AI message bubble, with Copy / Regenerate.

import SwiftUI
import AppKit

struct AssistantBubble: View {
    @EnvironmentObject var chatVM: ChatViewModel
    let text: String
    let isLast: Bool
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            RobotAvatar(size: 56)
            VStack(alignment: .leading, spacing: 12) {
                Text("AI Assistant").font(.system(size: 16, weight: .semibold)).foregroundColor(.appPurple)
                Text(text).font(.system(size: 17)).foregroundColor(.appInk).textSelection(.enabled)
                HStack(spacing: 12) {
                    PillAction(icon: "doc.on.doc", title: "Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                    }
                    if isLast && !chatVM.isSending {
                        PillAction(icon: "arrow.clockwise", title: "Regenerate") { chatVM.regenerate() }
                    }
                }
                .padding(.top, 4)
            }
            .padding(24).frame(maxWidth: .infinity, alignment: .leading).appCard()
        }
    }
}
