//
//  SyncStartView.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// SyncStartView.swift
// Onboarding step 4: Sync it. Start it.

import SwiftUI

struct SyncStartView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settingsVM: SettingsViewModel
    @EnvironmentObject var historyVM: HistoryViewModel

    var body: some View {
        OnboardingShell(step: 4, title: "Sync it. Start it.",
                        subtitle: "Connect once, then start chatting.",
                        buttonTitle: "Start chatting",
                        action: { state.finishOnboarding() }) {
            InfoRow(label: "AI tools status", detail: settingsVM.apiStatus)
            InfoRow(label: "History sync", detail: historyVM.isConnected ? "Connected" :
                        (historyVM.syncError ?? "connecting"))
            HStack {
                HStack(spacing: 0) {
                    Text(LocalizedStringKey("Morning reminder — 07:30"))
                    Text(" ")
                    Text(LocalizedStringKey(state.morningReminderEnabled ? "On" : "Off"))
                }
                .font(.system(size: 17, weight: .semibold)).foregroundColor(.appInk)
                Spacer()
                ToggleSwitch(isOn: Binding(get: { state.morningReminderEnabled },
                                           set: { state.setMorningReminder($0) }))
            }
            .padding(.horizontal, 26).frame(maxWidth: .infinity, minHeight: 68).appCard()
            InfoRow(text: "Your chosen tools can be changed from Settings and Tools.")
        }
        .onAppear { settingsVM.checkAPIStatus() }
    }
}
