//
//  PDFQuestion.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// PDFQuestion.swift
// One question or answer in PDF Ask Questions. Plain data only.

import Foundation

struct PDFQuestion: Identifiable {
    let id = UUID()
    let isUser: Bool
    let text: String
}
