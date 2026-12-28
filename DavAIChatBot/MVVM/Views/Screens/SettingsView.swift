//
//  SettingsView.swift
//  DavAIChatBot
//
//  Settings is a scrollable list. Every control writes through AppState so
//  preferences remain active across the whole app and survive relaunches.

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settingsVM: SettingsViewModel
    @EnvironmentObject var historyVM: HistoryViewModel
    @EnvironmentObject var purchases: PurchaseStore

    @State private var showProfile = false
    @State private var showAPIStatus = false
    @State private var showLanguagePicker = false
    @State private var showAppearancePicker = false
    @State private var draftName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                TabHeader(icon: "gearshape.fill", title: "Settings",
                          subtitle: "Customize your AI chatbot experience.")

                settingsSection("General Settings") {
                    Button {
                        draftName = state.userName
                        showProfile = true
                    } label: {
                        SettingsRow(icon: "person.fill", title: "Profile", detail: state.userName)
                    }
                    .buttonStyle(.plain)

                    settingsMenuRow(icon: "globe", title: "AI response language", detail: state.language,
                                    options: AppLanguage.allCases.map(\.rawValue), selection: $state.language,
                                    isPickerPresented: $showLanguagePicker)

                    settingsMenuRow(icon: "paintpalette.fill", title: "Appearance", detail: state.appearance,
                                    options: ["Light", "Dark", "System"], selection: $state.appearance,
                                    isPickerPresented: $showAppearancePicker)

                    Button {
                        showAPIStatus = true
                        settingsVM.checkAPIStatus()
                    } label: {
                        SettingsRow(icon: "chevron.left.forwardslash.chevron.right",
                                    title: "AI tools status", detail: settingsVM.apiStatus)
                    }
                    .buttonStyle(.plain)

                    if let error = historyVM.syncError {
                        HStack(spacing: 8) {
                            Image(systemName: "icloud.slash").font(.system(size: 12))
                            Text("History sync: \(error)").lineLimit(2)
                        }
                        .font(.system(size: 12))
                        .foregroundColor(.orange)
                        .padding(.vertical, 10)
                    }
                }

                settingsSection("Usage & Plan") {
                    if !purchases.hasCheckedEntitlements {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Checking your subscription...")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.appMuted)
                            Spacer()
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .appCard()
                    } else if purchases.isPro {
                        usageStats
                    } else {
                        Button {
                            settingsVM.showSubscription = true
                        } label: {
                            HStack(spacing: 14) {
                                ProBadge()
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Usage analytics are a Pro feature")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.appInk)
                                    Text("Unlock chat, token, tool and saved-item usage.")
                                        .font(.system(size: 13))
                                        .foregroundColor(.appMuted)
                                }
                                Spacer(minLength: 12)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.appMuted)
                            }
                            .padding(18)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appCard()
                        }
                        .buttonStyle(.plain)
                    }
                }

                settingsSection("Sync & Privacy") {
                    SettingsToggleRow(icon: "square.and.arrow.down.fill",
                                      title: "Save chat history",
                                      detail: state.saveHistory ? "New chats and tool results will be saved." : "New chats and tool results won't be saved.",
                                      isOn: $state.saveHistory)
                    SettingsToggleRow(icon: "mic.fill",
                                      title: "Voice input",
                                      detail: state.voiceInputEnabled ? "Allow voice input in Voice Chat." : "Voice input is turned off.",
                                      isOn: $state.voiceInputEnabled)
                    SettingsToggleRow(icon: "bell.fill",
                                      title: "Notifications",
                                      detail: state.isRequestingNotifications ? "Requesting permission…" :
                                        (state.notificationPermissionDenied ? "Allow alerts in System Settings." : "Allow reminder alerts."),
                                      isOn: Binding(get: { state.notificationsEnabled }, set: state.setNotifications),
                                      isDisabled: state.isRequestingNotifications)
                    SettingsToggleRow(icon: "clock.fill",
                                      title: "Morning reminder",
                                      detail: state.notificationsEnabled ? "Daily at 07:30 local time." :
                                        (state.notificationPermissionDenied ? "Tap to allow alerts in System Settings." : "Tap to allow alerts and schedule 07:30."),
                                      isOn: Binding(get: { state.morningReminderEnabled }, set: state.setMorningReminder),
                                      isDisabled: state.isRequestingNotifications)
                }

                settingsSection("Visible Tools") {
                    ForEach(AppState.configurableTools) { tool in
                        SettingsToggleRow(icon: tool.icon,
                                          assetName: tool.assetName,
                                          title: tool.title,
                                          detail: "Show in the Tools tab",
                                          isOn: Binding(get: { state.isToolEnabled(tool) },
                                                        set: { state.setToolEnabled(tool, enabled: $0) }))
                    }
                }

                Button { settingsVM.showSubscription = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "crown.fill")
                        Text("Plans and billing")
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(AppTheme.mainGradient)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 40)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .task {
            await state.refreshNotificationStatus()
            settingsVM.checkAPIStatus()
        }
        .sheet(isPresented: $showProfile) { profileSheet }
        .sheet(isPresented: $showAPIStatus) { apiStatusSheet }
    }

    @ViewBuilder
    private func settingsSection<Content: View>(_ title: String,
                                                 @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(LocalizedStringKey(title))
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.appInk)
                .padding(.bottom, 4)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func settingsMenuRow(icon: String, title: String, detail: String,
                                 options: [String], selection: Binding<String>,
                                 isPickerPresented: Binding<Bool>) -> some View {
        Button {
            isPickerPresented.wrappedValue = true
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    Image(systemName: icon)
                        .foregroundColor(.appPurple)
                        .frame(width: 40, height: 40)
                        .background(Color.appPurpleSoft)
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey(title))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.appInk)
                        Text(LocalizedStringKey(detail))
                            .font(.system(size: 13))
                            .foregroundColor(.appMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 16)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.appMuted)
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                Divider()
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(detail)")
        .accessibilityHint("Choose \(title)")
        .popover(isPresented: isPickerPresented,
                 attachmentAnchor: .point(UnitPoint(x: 1, y: 0.5)), arrowEdge: .leading) {
            selectionPicker(title: title, options: options,
                            selection: selection, isPickerPresented: isPickerPresented)
        }
    }

    private var usageStats: some View {
        ViewThatFits {
            HStack(spacing: 16) {
                usageStatCards
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                usageStatCards
            }
        }
    }

    @ViewBuilder
    private var usageStatCards: some View {
        StatCard(icon: "bubble.left.and.bubble.right.fill", tint: .appPurple,
                 title: "TOTAL CHATS", value: "\(state.totalChats)", note: "All time",
                 bars: [0.4, 0.55, 0.75])
        StatCard(icon: "circle.grid.2x2.fill", tint: .orange,
                 title: "TOKENS USED", value: state.tokensText, note: "Reported by the API",
                 bars: [0.35, 0.55, 0.8])
        StatCard(icon: "wrench.and.screwdriver.fill", tint: .blue,
                 title: "TOOLS RUN", value: "\(state.toolsRun)", note: "Scans & summaries",
                 bars: [0.4, 0.7, 1.0])
        StatCard(icon: "clock.arrow.circlepath", tint: .green,
                 title: "SAVED ITEMS", value: "\(historyVM.savedChats.count)", note: "Chats and results",
                 bars: [0.3, 0.55, 0.9])
    }

    private func selectionPicker(title: String, options: [String],
                                 selection: Binding<String>,
                                 isPickerPresented: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(LocalizedStringKey(title))
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.appInk)
                .padding(.bottom, 4)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(options, id: \.self) { option in
                        Button {
                            selection.wrappedValue = option
                            isPickerPresented.wrappedValue = false
                        } label: {
                            HStack(spacing: 10) {
                                Text(LocalizedStringKey(option))
                                Spacer(minLength: 12)
                                if selection.wrappedValue == option {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.appPurple)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                    }
                }
            }
            .frame(maxHeight: 420)
        }
        .padding(14)
        .frame(width: 230)
    }

    private var profileSheet: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("Profile", systemImage: "person.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.appInk)
            Text("Choose the name your assistant should use.")
                .font(.system(size: 13))
                .foregroundColor(.appMuted)
            TextField("Your name", text: $draftName)
                .textFieldStyle(.roundedBorder)
                .onSubmit(saveProfile)
            HStack {
                Spacer()
                Button("Cancel") { showProfile = false }
                Button("Save", action: saveProfile)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 380)
    }

    private var apiStatusSheet: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("AI tools status", systemImage: "chevron.left.forwardslash.chevron.right")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.appInk)
            HStack(spacing: 10) {
                Circle()
                    .fill(settingsVM.isCheckingAPI ? Color.orange : (settingsVM.apiIsHealthy ? Color.appGreen : Color.red))
                    .frame(width: 10, height: 10)
                Text(LocalizedStringKey(settingsVM.isCheckingAPI ? "Checking connection…" : settingsVM.apiStatus))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.appInk)
            }
            ForEach(settingsVM.apiChecks) { check in
                HStack(spacing: 10) {
                    Image(systemName: check.available ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundColor(check.available ? .appGreen : .red)
                    Text(check.title)
                    Spacer()
                    Text(check.available ? "Available" : "Unavailable")
                        .foregroundColor(.appMuted)
                }
                .font(.system(size: 13))
            }
            Text("Checks model access and usage storage without a paid AI request. A tool's actual response is verified when you use it.")
                .font(.system(size: 13))
                .foregroundColor(.appMuted)
            HStack {
                Spacer()
                Button("Close") { showAPIStatus = false }
                Button("Check again") { settingsVM.checkAPIStatus() }
                    .disabled(settingsVM.isCheckingAPI)
            }
        }
        .padding(28)
        .frame(width: 460)
    }

    private func saveProfile() {
        let name = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { state.userName = name }
        showProfile = false
    }
}
