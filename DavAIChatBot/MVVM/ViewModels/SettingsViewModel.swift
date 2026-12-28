//
//  SettingsViewModel.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//


import SwiftUI
import Combine

struct AIStatusCheck: Identifiable {
    let id: String
    let title: String
    let available: Bool
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var showSubscription = false
    @Published var apiStatus = "Checking..."
    @Published var isCheckingAPI = false
    @Published var lastCheckedAt: Date?
    @Published var apiChecks: [AIStatusCheck] = []
    @Published var apiIsHealthy = false

    func checkAPIStatus() {
        guard !isCheckingAPI else { return }
        isCheckingAPI = true
        apiStatus = "Checking..."
        apiChecks = []
        apiIsHealthy = false
        Task {
            do {
                let health = try await AIProxyService.checkStatus()
                let labels = [
                    ("chat", "Chat, PDF and text tools"),
                    ("coin", "Coin Scanner"),
                    ("images", "Image Generator and Photo Editor"),
                    ("transcription", "Audio to Text"),
                    ("speech", "Text to Speech"),
                    ("quota", "Usage limits")
                ]
                apiChecks = labels.map { key, title in
                    AIStatusCheck(id: key, title: title, available: health.checks[key] == true)
                }
                apiIsHealthy = health.ready
                apiStatus = health.ready ? "Models & quota ready" : "Some AI tools unavailable"
            } catch {
                apiStatus = error.localizedDescription
            }
            lastCheckedAt = Date()
            isCheckingAPI = false
        }
    }
}
