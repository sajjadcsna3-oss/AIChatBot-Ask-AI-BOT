//
//  ToolCard.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// ToolCard.swift
// One card in the Tools grid.

import SwiftUI

struct ToolCard: View {
    let tool: ToolKind
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                Image(tool.assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 64, height: 64, alignment: .leading)
                    Spacer()
                    if tool.requiresPro { ProBadge() }
                }
                Text(LocalizedStringKey(tool.title)).font(.system(size: 18, weight: .bold)).foregroundColor(.appInk)
                Text(LocalizedStringKey(tool.subtitle)).font(.system(size: 14)).foregroundColor(.appMuted)
                    .frame(height: 38, alignment: .top)
                HStack(spacing: 6) { Text("Open"); Image(systemName: "arrow.right") }
                    .font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                    .padding(.horizontal, 22).frame(height: 42)
                    .background(AppTheme.mainGradient).clipShape(Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .appCard()
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
