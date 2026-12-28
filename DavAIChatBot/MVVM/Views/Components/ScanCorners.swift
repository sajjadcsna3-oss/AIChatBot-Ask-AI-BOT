//
//  ScanCorners.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// ScanCorners.swift
// White corner brackets inside the coin viewfinder.

import SwiftUI

struct ScanCorners: View {
    var body: some View {
        GeometryReader { geo in
            let w: CGFloat = 44, h: CGFloat = 44, inset: CGFloat = 24
            Path { p in
                p.move(to: CGPoint(x: inset + w, y: inset)); p.addLine(to: CGPoint(x: inset, y: inset)); p.addLine(to: CGPoint(x: inset, y: inset + h))
                p.move(to: CGPoint(x: geo.size.width - inset - w, y: inset)); p.addLine(to: CGPoint(x: geo.size.width - inset, y: inset)); p.addLine(to: CGPoint(x: geo.size.width - inset, y: inset + h))
                p.move(to: CGPoint(x: inset + w, y: geo.size.height - inset)); p.addLine(to: CGPoint(x: inset, y: geo.size.height - inset)); p.addLine(to: CGPoint(x: inset, y: geo.size.height - inset - h))
                p.move(to: CGPoint(x: geo.size.width - inset - w, y: geo.size.height - inset)); p.addLine(to: CGPoint(x: geo.size.width - inset, y: geo.size.height - inset)); p.addLine(to: CGPoint(x: geo.size.width - inset, y: geo.size.height - inset - h))
            }
            .stroke(Color.white, lineWidth: 4)
        }
    }
}

