//
//  PromptChip.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// PromptChip.swift
// One suggested prompt chip on the Dashboard. Tap = send it.

import SwiftUI

struct PromptChip: View {
    @EnvironmentObject var chatVM: ChatViewModel
    let icon: String
    let text: String
    var action: (() -> Void)? = nil
    var body: some View {
        Button { if let action { action() } else { chatVM.send(text) } } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundColor(.appPurple)
                Text(LocalizedStringKey(text)).font(.system(size: 15, weight: .medium)).foregroundColor(.appInk)
            }
            .padding(.horizontal, 24).frame(height: 54)
            .background(Color.appSurface.opacity(0.9)).clipShape(Capsule())
            .shadow(color: Color.appPurple.opacity(0.08), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
    }
}
