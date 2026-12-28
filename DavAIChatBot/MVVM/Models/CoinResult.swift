//
//  CoinResult.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// CoinResult.swift
// Result of one coin scan. Plain data only.
// Full details for any coin in the world — when it was issued,
// how long it circulated, composition, shape, edge, mint,
// what both sides show, and a short history.

import Foundation

struct CoinResult: Identifiable, Codable {
    let id: UUID
    let country: String
    let denomination: String
    let year: String
    let metal: String
    let weight: String
    let diameter: String
    let value: String
    let confidence: Double
    // Full details. Defaults keep old code working.
    let issued: String
    let inCirculation: String
    let composition: String
    let shape: String
    let edge: String
    let mint: String
    let obverse: String
    let reverse: String
    let about: String
    let sources: [String]?

    init(country: String, denomination: String, year: String, metal: String,
         weight: String, diameter: String, value: String, confidence: Double,
         issued: String = "Unknown", inCirculation: String = "Unknown",
         composition: String = "Unknown", shape: String = "Round",
         edge: String = "Unknown", mint: String = "Unknown",
         obverse: String = "Unknown", reverse: String = "Unknown",
         about: String = "", sources: [String] = []) {
        self.id = UUID()
        self.country = country
        self.denomination = denomination
        self.year = year
        self.metal = metal
        self.weight = weight
        self.diameter = diameter
        self.value = value
        self.confidence = confidence
        self.issued = issued
        self.inCirculation = inCirculation
        self.composition = composition
        self.shape = shape
        self.edge = edge
        self.mint = mint
        self.obverse = obverse
        self.reverse = reverse
        self.about = about
        self.sources = sources
    }

    var confidenceText: String { "\(Int(confidence * 100))% Match" }
    var title: String { "\(denomination) — \(country)" }
}
