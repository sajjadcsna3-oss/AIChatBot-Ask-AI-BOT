//
//  AppState.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

import SwiftUI
import Combine

extension Notification.Name {
    static let apiUsageRecorded = Notification.Name("apiUsageRecorded")
}
enum AppPhase { case splash, welcomePro, onboarding, main }

enum AppMenu: String, CaseIterable, Identifiable {
    case chat = "Chat"
    case tools = "Tools"
    case coinScanner = "Coin Scanner"
    case pdfScanner = "PDF Scanner"
    case history = "History"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .chat: return "bubble.left.and.bubble.right.fill"
        case .tools: return "wrench.and.screwdriver.fill"
        case .coinScanner: return "circle.grid.2x2.fill"
        case .pdfScanner: return "doc.text.fill"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape.fill"
        }
    }

    var assetName: String {
        switch self {
        case .chat: return "ChatIcon"
        case .tools: return "ToolsIcon"
        case .coinScanner: return "CoinIcon"
        case .pdfScanner: return "PdfIcon"
        case .history: return "HistoryIcon"
        case .settings: return "SettingsIcon"
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    static let freeDailyChatLimit = 5
    static let proDailyChatLimit = 25

    /// The settings screen and the Tools screen intentionally use the same
    /// collection. Keeping this mapping in AppState prevents a setting from
    /// appearing to change while the corresponding tool stays visible.
    static let configurableTools = ToolKind.allCases

    static var toolTitles: [String] {
        configurableTools.map { "\($0.title) — \($0.subtitle)" }
    }

    private let store = UserDefaults.standard
    private var usageObserver: AnyCancellable?

    @Published var phase: AppPhase = .splash
    @Published var menu: AppMenu = .chat
    @Published var activeTool: ToolKind?
    @Published var chosenNeed = 0
    @Published var enabledTools = Array(repeating: true, count: ToolKind.allCases.count) {
        didSet { store.set(enabledTools, forKey: "app_enabledTools") }
    }

    @Published var userName = "Friend" { didSet { store.set(userName, forKey: "app_name") } }
    @Published var totalChats = 0 { didSet { store.set(totalChats, forKey: "app_chats") } }
    @Published var tokensUsed = 0 { didSet { store.set(tokensUsed, forKey: "app_tokensActual") } }
    @Published var apiCalls = 0 { didSet { store.set(apiCalls, forKey: "app_callsActual") } }
    @Published var toolsRun = 0 { didSet { store.set(toolsRun, forKey: "app_tools") } }

    @Published var saveHistory = true { didSet { store.set(saveHistory, forKey: "app_saveHistory") } }
    @Published var voiceInputEnabled = true { didSet { store.set(voiceInputEnabled, forKey: "app_voiceInput") } }
    @Published var notificationsEnabled = false { didSet { store.set(notificationsEnabled, forKey: "app_notifications") } }
    @Published var morningReminderEnabled = false { didSet { store.set(morningReminderEnabled, forKey: "app_morningReminder") } }
    @Published private(set) var isRequestingNotifications = false
    @Published var showNotificationSettingsPrompt = false
    @Published private(set) var notificationPermissionDenied = false
    @Published var language = "English" { didSet { store.set(language, forKey: "app_language") } }
    @Published var appearance = "Light" { didSet { store.set(appearance, forKey: "app_appearance") } }
    @Published var selectedChatModelID = ChatModel.luna.rawValue {
        didSet { store.set(selectedChatModelID, forKey: "app_selectedChatModel") }
    }
    @Published private(set) var dailyChatRequests = 0

    private var chatUsageDate = Date.distantPast

    var appLanguage: AppLanguage { AppLocalization.language(for: language) }
    var appLocale: Locale { appLanguage.locale }

    var hasOnboarded: Bool {
        get { store.bool(forKey: "app_onboarded") }
        set { store.set(newValue, forKey: "app_onboarded") }
    }

    init() {
        phase = store.bool(forKey: "app_onboarded") ? .splash : .welcomePro
        userName = store.string(forKey: "app_name") ?? "Friend"
        totalChats = store.integer(forKey: "app_chats")
        tokensUsed = store.integer(forKey: "app_tokensActual")
        apiCalls = store.integer(forKey: "app_callsActual")
        toolsRun = store.integer(forKey: "app_tools")
        let storedTools = store.array(forKey: "app_enabledTools") as? [Bool] ?? []
        if storedTools.count == ToolKind.allCases.count {
            enabledTools = storedTools
        } else {
            // Migrate the original four-tool preference without hiding newly
            // added tools for existing users.
            enabledTools = ToolKind.allCases.indices.map { index in
                storedTools.indices.contains(index) ? storedTools[index] : true
            }
        }
        saveHistory = store.object(forKey: "app_saveHistory") as? Bool ?? true
        voiceInputEnabled = store.object(forKey: "app_voiceInput") as? Bool ?? true
        notificationsEnabled = store.object(forKey: "app_notifications") as? Bool ?? false
        morningReminderEnabled = store.bool(forKey: "app_morningReminder")
        language = store.string(forKey: "app_language") ?? "English"
        appearance = store.string(forKey: "app_appearance") ?? "Light"
        let savedModel = store.string(forKey: "app_selectedChatModel") ?? ChatModel.luna.rawValue
        selectedChatModelID = ChatModel(rawValue: savedModel)?.rawValue ?? ChatModel.luna.rawValue
        chatUsageDate = store.object(forKey: "app_chatUsageDate") as? Date ?? .distantPast
        dailyChatRequests = store.integer(forKey: "app_dailyChatRequests")
        resetDailyChatUsageIfNeeded()
        NotificationService.updateMorningReminder(enabled: notificationsEnabled && morningReminderEnabled)
        usageObserver = NotificationCenter.default.publisher(for: .apiUsageRecorded)
            .sink { [weak self] notification in
                Task { @MainActor in
                    self?.apiCalls += 1
                    self?.tokensUsed += notification.userInfo?["tokens"] as? Int ?? 0
                    if let dailyRequests = notification.userInfo?["dailyChatRequests"] as? Int {
                        self?.dailyChatRequests = max(self?.dailyChatRequests ?? 0, dailyRequests)
                        self?.store.set(self?.dailyChatRequests ?? dailyRequests, forKey: "app_dailyChatRequests")
                    }
                }
            }
    }

    var dayPart: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "Morning" : (h < 17 ? "Afternoon" : "Evening")
    }

    var dayPartKey: String { dayPart }
    var localizedDayPart: String {
        AppLocalization.localizedString(dayPartKey, locale: appLocale)
    }

    var greetingKey: String { "Good \(dayPart.lowercased()), " }

    var dateText: String {
        let f = DateFormatter()
        f.locale = appLocale
        f.dateFormat = "EEE, d MMM"
        return f.string(from: Date())
    }

    var tokensText: String {
        tokensUsed >= 1000
            ? String(format: "%.1fK", Double(tokensUsed) / 1000)
            : "\(tokensUsed)"
    }

    var apiUsageText: String { "\(apiCalls)" }

    var selectedChatModel: ChatModel {
        ChatModel(rawValue: selectedChatModelID) ?? .luna
    }

    func dailyChatLimit(isPro: Bool) -> Int {
        isPro ? Self.proDailyChatLimit : Self.freeDailyChatLimit
    }

    func remainingChatRequests(isPro: Bool) -> Int {
        resetDailyChatUsageIfNeeded()
        return max(0, dailyChatLimit(isPro: isPro) - dailyChatRequests)
    }

    /// Checks the plan-specific daily chat allowance and model access.
    func canUseChatRequest(isPro: Bool) -> Bool {
        resetDailyChatUsageIfNeeded()
        guard isPro || dailyChatRequests < Self.freeDailyChatLimit else { return false }
        guard isPro || !selectedChatModel.isProOnly else { return false }
        return dailyChatRequests < dailyChatLimit(isPro: isPro)
    }

    /// Records a chat request attempt so retries cannot bypass the daily cap.
    func recordChatRequest() {
        resetDailyChatUsageIfNeeded()
        dailyChatRequests += 1
        store.set(dailyChatRequests, forKey: "app_dailyChatRequests")
    }

    private func resetDailyChatUsageIfNeeded() {
        var quotaCalendar = Calendar(identifier: .gregorian)
        quotaCalendar.timeZone = TimeZone(identifier: "Asia/Karachi") ?? .current
        guard !quotaCalendar.isDateInToday(chatUsageDate) else { return }
        chatUsageDate = Date()
        dailyChatRequests = 0
        store.set(chatUsageDate, forKey: "app_chatUsageDate")
        store.set(dailyChatRequests, forKey: "app_dailyChatRequests")
    }

    func finishOnboarding() {
        hasOnboarded = true
        switch chosenNeed {
        case 1: menu = .coinScanner
        case 2: menu = .pdfScanner
        case 3: menu = .tools
        default: menu = .chat
        }
        phase = .main
    }

    func setNotifications(_ enabled: Bool) {
        guard !isRequestingNotifications else { return }
        guard enabled else {
            notificationsEnabled = false
            morningReminderEnabled = false
            NotificationService.updateMorningReminder(enabled: false)
            return
        }

        isRequestingNotifications = true
        Task {
            if await NotificationService.permissionDenied() {
                notificationPermissionDenied = true
                notificationsEnabled = false
                morningReminderEnabled = false
                isRequestingNotifications = false
                NotificationService.updateMorningReminder(enabled: false)
                showNotificationSettingsPrompt = true
                return
            }

            let granted = await NotificationService.requestPermission()
            isRequestingNotifications = false
            notificationsEnabled = granted
            let permissionIsDenied = await NotificationService.permissionDenied()
            notificationPermissionDenied = !granted && permissionIsDenied
            if !granted {
                morningReminderEnabled = false
                if notificationPermissionDenied { showNotificationSettingsPrompt = true }
            }
            NotificationService.updateMorningReminder(enabled: notificationsEnabled && morningReminderEnabled)
        }
    }

    func setMorningReminder(_ enabled: Bool) {
        guard !isRequestingNotifications else { return }
        morningReminderEnabled = enabled
        if enabled && !notificationsEnabled { setNotifications(true) }
        else { NotificationService.updateMorningReminder(enabled: enabled && notificationsEnabled) }
    }

    func refreshNotificationStatus() async {
        let granted = await NotificationService.permissionGranted()
        notificationPermissionDenied = await NotificationService.permissionDenied()
        if !granted {
            notificationsEnabled = false
            morningReminderEnabled = false
        }
        NotificationService.updateMorningReminder(enabled: granted && notificationsEnabled && morningReminderEnabled)
    }

    func isToolEnabled(_ tool: ToolKind) -> Bool {
        guard let index = ToolKind.allCases.firstIndex(of: tool), enabledTools.indices.contains(index) else {
            return true
        }
        return enabledTools[index]
    }

    func setToolEnabled(_ tool: ToolKind, enabled: Bool) {
        guard let index = ToolKind.allCases.firstIndex(of: tool), enabledTools.indices.contains(index) else { return }
        enabledTools[index] = enabled
    }
}
