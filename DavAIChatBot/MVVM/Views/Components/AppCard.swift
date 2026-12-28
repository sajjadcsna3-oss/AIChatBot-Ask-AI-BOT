//
//  AppCard.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// AppCard.swift
// White card style used everywhere. Use .appCard() on any view.

import SwiftUI

struct AppCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.appSurface.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Color.appPurple.opacity(0.10), radius: 14, y: 6)
    }
}

extension View {
    func appCard() -> some View { modifier(AppCardStyle()) }
}
