//
//  CoinScannerService.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
/// CoinScannerService.swift
// Identifies coins through OpenAI using authenticated Firebase configuration.
// ONE photo is enough — the back photo is optional, not required.
// The photo is sent to OpenAI, read, and full details come back as JSON.

import Foundation
import AppKit
import CoreFoundation
                                             
enum CoinScannerService {
    static func identify(front: NSImage, back: NSImage?) async throws -> CoinResult {
        try PurchaseStore.shared.requireAccess(to: .coinScanner)
        guard let frontBase64 = jpegBase64(front) else {
            throw ChatError.api("Coin photo is too large or could not be converted. Please choose a clearer, smaller PNG or JPG image.")
        }
        var payload: [String: Any] = ["operation": "coin", "front": frontBase64]
        if let back {
            guard let backBase64 = jpegBase64(back) else {
                throw ChatError.api("The back photo is too large or could not be converted. Please choose a clearer, smaller image.")
            }
            payload["back"] = backBase64
        }
        var (contentText, tokens, _) = try await AIProxyService.send(payload, timeout: 170)
        NotificationCenter.default.post(name: .apiUsageRecorded, object: nil, userInfo: ["tokens": tokens])
        if contentText.hasPrefix("```") {
            contentText = contentText
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let coinData = contentText.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: coinData),
              let dict = object as? [String: Any] else {
            throw ChatError.api("The AI returned an unreadable coin result. Please scan again with a clearer photo.")
        }
        func s(_ key: String) -> String {
            guard let value = dict[key] else { return "Unknown" }
            if let string = value as? String {
                let cleaned = string.trimmingCharacters(in: .whitespacesAndNewlines)
                return cleaned.isEmpty ? "Unknown" : cleaned
            }
            if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
                return number.stringValue
            }
            return "Unknown"
        }
        let confidence: Double = {
            if let number = dict["confidence"] as? Double { return number }
            if let number = dict["confidence"] as? Int { return Double(number) }
            if let text = (dict["confidence"] as? String)?.lowercased() {
                if let number = Double(text) { return number }
                if text.contains("high") { return 0.9 }
                if text.contains("medium") { return 0.6 }
                if text.contains("low") { return 0.25 }
            }
            return 0
        }()
        let sources = (dict["sources"] as? [String] ?? []).compactMap { source -> String? in
            guard let url = URL(string: source), url.scheme == "https", url.host != nil else { return nil }
            return url.absoluteString
        }
        return CoinResult(
            country: s("country"), denomination: s("denomination"), year: s("year"),
            metal: s("metal"), weight: s("weight"), diameter: s("diameter"), value: s("value"),
            confidence: min(1, max(0, confidence)),
            issued: s("issued"), inCirculation: s("inCirculation"),
            composition: s("composition"), shape: s("shape"), edge: s("edge"),
            mint: s("mint"), obverse: s("obverse"), reverse: s("reverse"),
            about: s("about") == "Unknown" ? "" : s("about"),
            sources: sources
        )
    }

    // Bound photo resolution and upload size while keeping coin inscriptions legible.
    private static func jpegBase64(_ image: NSImage, maxDimension: CGFloat = 1536) -> String? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        let w = CGFloat(rep.pixelsWide), h = CGFloat(rep.pixelsHigh)
        guard w > 0, h > 0 else { return nil }
        let scale = min(1, maxDimension / max(w, h))
        for resizeScale in [scale, min(scale, 0.72)] {
            let size = NSSize(width: w * resizeScale, height: h * resizeScale)
            let resized = NSImage(size: size)
            resized.lockFocus()
            NSGraphicsContext.current?.imageInterpolation = .high
            image.draw(in: NSRect(origin: .zero, size: size))
            resized.unlockFocus()
            guard let tiff2 = resized.tiffRepresentation,
                  let rep2 = NSBitmapImageRep(data: tiff2) else { continue }
            for quality in [0.78, 0.66, 0.54] {
                guard let data = rep2.representation(using: .jpeg, properties: [.compressionFactor: quality]) else { continue }
                if data.count <= 2_000_000 { return data.base64EncodedString() }
            }
        }
        return nil
    }
}
