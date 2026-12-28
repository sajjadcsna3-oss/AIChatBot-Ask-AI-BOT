// AIChatbotApp.swift
// AIChatbot — macOS ONLY (not iOS, not iPad)
// App entry. Flow: Splash -> Onboarding -> Main shell.
// API configuration is fetched from Firebase; StoreKit owns Pro entitlements.

import SwiftUI
import Combine
@main
struct AIChatbotApp: App {
    @StateObject private var appState: AppState
    @StateObject private var chatViewModel: ChatViewModel
    @StateObject private var toolsViewModel: ToolsViewModel
    @StateObject private var coinViewModel: CoinScannerViewModel
    @StateObject private var pdfViewModel: PDFScannerViewModel
    @StateObject private var historyViewModel: HistoryViewModel
    @StateObject private var settingsViewModel = SettingsViewModel()
    @StateObject private var purchases = PurchaseStore.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let state = AppState()
        let history = HistoryViewModel()
        _appState = StateObject(wrappedValue: state)
        _historyViewModel = StateObject(wrappedValue: history)
        _coinViewModel = StateObject(wrappedValue: CoinScannerViewModel(appState: state))
        _pdfViewModel = StateObject(wrappedValue: PDFScannerViewModel(history: history, appState: state))
        _chatViewModel = StateObject(wrappedValue: ChatViewModel(appState: state, history: history))
        _toolsViewModel = StateObject(wrappedValue: ToolsViewModel(appState: state, history: history))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(chatViewModel)
                .environmentObject(toolsViewModel)
                .environmentObject(coinViewModel)
                .environmentObject(pdfViewModel)
                .environmentObject(historyViewModel)
                .environmentObject(settingsViewModel)
                .environmentObject(purchases)
                .frame(minWidth: 1100, minHeight: 700)
                .task {
                    historyViewModel.startSync()
                    await purchases.start()
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        Task {
                            await purchases.refreshEntitlements()
                            await appState.refreshNotificationStatus()
                        }
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Chat") {
                    chatViewModel.newChat()
                    appState.menu = .chat
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ZStack {
            switch state.phase {
            case .splash:
                SplashView()
            case .welcomePro:
                WelcomeProView()
            case .onboarding:
                OnboardingFlowView()
            case .main:
                MainShellView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: state.phase)
        .environment(\.locale, state.appLocale)
        .environment(\.layoutDirection, state.appLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
        .preferredColorScheme(state.appearance == "System" ? nil : (state.appearance == "Dark" ? .dark : .light))
        .alert("Notifications are turned off", isPresented: $state.showNotificationSettingsPrompt) {
            Button("Open System Settings") { NotificationService.openNotificationSettings() }
            Button("Not Now", role: .cancel) { }
        } message: {
            Text("Allow notifications for AI Chatbot in System Settings, then turn on the reminder again.")
        }
    }
}
