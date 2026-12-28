//
//  InfoRow.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// InfoRow.swift
// One info row, used in SyncStartView.

import SwiftUI

struct InfoRow: View {
    let text: String
    let detail: String?

    init(text: String) {
        self.text = text
        self.detail = nil
    }

    init(label: String, detail: String) {
        self.text = label
        self.detail = detail
    }

    var body: some View {
        HStack {
            if let detail {
                Text(LocalizedStringKey(text)).font(.system(size: 17, weight: .semibold)).foregroundColor(.appInk)
                Text(" — ").font(.system(size: 17, weight: .semibold)).foregroundColor(.appInk)
                Text(LocalizedStringKey(detail)).font(.system(size: 17, weight: .semibold)).foregroundColor(.appInk)
            } else {
                Text(LocalizedStringKey(text)).font(.system(size: 17, weight: .semibold)).foregroundColor(.appInk)
            }
            Spacer()
        }
        .padding(.horizontal, 26).frame(maxWidth: .infinity, minHeight: 68).appCard()
    }
}
