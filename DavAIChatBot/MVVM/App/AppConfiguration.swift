//
//  AppConfiguration.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// AppConfiguration.swift
// Non-secret app configuration. OpenAI credentials stay in Cloudflare Worker Secrets.

import Foundation

enum AppConfiguration {
    // Put each App Store Connect auto-renewable subscription ID in this list.
    // StoreKit supplies the product name, localized price, and billing period.
    static let proProductIDs = [
        "com.Sajjad.project.AIChatBot.pro.monthly",
        "com.Sajjad.project.AIChatBot.pro.yearly"
    ]
    // Hosted legal documents linked from the subscription screen.
    static let privacyPolicyURL: URL? = URL(string: "https://sites.google.com/view/codebycatalyst/Privacy-Policy")
    static let termsURL = URL(string: "https://sites.google.com/view/codebycatalyst/Terms-of-use")!
    // Firebase Realtime Database. Project: ai-chatbot-ask-ai-bot.
    // URL taken from the Firebase Console (Realtime Database page).
    static let firebaseDatabaseURL = "https://ai-chatbot-ask-ai-bot-default-rtdb.firebaseio.com"
    // Public Worker address. The OpenAI key belongs only in Worker Secrets.
    static let aiProxyURL = URL(string: "https://ai-chatbot-proxy.sajjadcsna3.workers.dev/")!

}
