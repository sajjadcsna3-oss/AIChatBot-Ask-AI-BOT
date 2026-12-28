//
//  SidebarRow.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// SidebarRow.swift
// One row in the sidebar menu.

import SwiftUI

struct SidebarRow: View {
    let item: AppMenu
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(selected ? selectedAssetName : item.assetName)
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
                    .padding(5)
                    .frame(width: 40, height: 40)
                Text(LocalizedStringKey(item.rawValue))
                    .font(.system(size: 16, weight: selected ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .layoutPriority(1)
                Spacer()
                if item == .coinScanner || item == .pdfScanner { ProBadge() }
            }
            .foregroundColor(selected ? Color.white : Color.appInk.opacity(0.75))
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 48)
            .contentShape(Rectangle())
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 18, style: .continuous).fill(AppTheme.mainGradient)
                        .shadow(color: Color.appPurple.opacity(0.3), radius: 8, y: 4)
                }
            }
        }
        .buttonStyle(.plain)
    }

    /// Each selected row has a white asset for contrast on the purple background.
    private var selectedAssetName: String {
        switch item {
        case .chat: return "ChatIconSelected"
        case .tools: return "ToolsIconSelected"
        case .coinScanner: return "CoinIconSelected"
        case .pdfScanner: return "PdfIconSelected"
        case .history: return "HistoryIconSelected"
        case .settings: return "SettingsIconSelected"
        }
    }
}
