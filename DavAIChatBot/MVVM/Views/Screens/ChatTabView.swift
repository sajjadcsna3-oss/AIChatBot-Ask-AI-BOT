//
//  ChatTabView.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// ChatTabView.swift
// Chat tab: Dashboard when empty, Conversation after first message.

import SwiftUI

struct ChatTabView: View {
    @EnvironmentObject var chatVM: ChatViewModel
    @EnvironmentObject var state: AppState
    @EnvironmentObject var purchases: PurchaseStore
    @EnvironmentObject var settingsVM: SettingsViewModel
    @State private var didAutoShowUpgrade = false
    var body: some View {
        VStack(spacing: 0) {
            if chatVM.messages.isEmpty { DashboardView() } else { ChatConversationView() }
            ChatModelPicker()
                .padding(.horizontal, 40)
                .padding(.top, 8)
            if let error = chatVM.lastError {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(error)
                    Spacer()
                    if chatVM.shouldShowUpgrade {
                        Button("View Pro Plans") { settingsVM.showSubscription = true }
                    } else if !error.localizedCaseInsensitiveContains("limit") &&
                                !error.localizedCaseInsensitiveContains("capacity") {
                        Button("Retry") { chatVM.regenerate() }
                    }
                }
                .font(.system(size: 13)).foregroundColor(.red)
                .padding(.horizontal, 40)
            }
            ComposerBar().padding(.horizontal, 40).padding(.top, 8).padding(.bottom, 24)
        }
        .onAppear { showUpgradeIfLimitReached() }
        .onChange(of: state.dailyChatRequests) { _, _ in showUpgradeIfLimitReached() }
        .onChange(of: chatVM.isSending) { _, isSending in
            if !isSending { showUpgradeIfLimitReached() }
        }
        .onChange(of: chatVM.shouldShowUpgrade) { _, shouldShow in
            if shouldShow { showUpgradeIfLimitReached(force: true) }
        }
        .onChange(of: purchases.isPro) { _, isPro in
            if isPro {
                chatVM.shouldShowUpgrade = false
                didAutoShowUpgrade = false
            } else {
                showUpgradeIfLimitReached()
            }
        }
        .onChange(of: purchases.hasCheckedEntitlements) { _, checked in
            if checked { showUpgradeIfLimitReached() }
        }
    }

    private func showUpgradeIfLimitReached(force: Bool = false) {
        guard purchases.hasCheckedEntitlements, !purchases.isPro,
              !chatVM.isSending, !didAutoShowUpgrade,
              force || state.dailyChatRequests >= AppState.freeDailyChatLimit else { return }
        didAutoShowUpgrade = true
        settingsVM.showSubscription = true
    }
}

private struct ChatModelPicker: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var purchases: PurchaseStore
    @EnvironmentObject private var settingsVM: SettingsViewModel
    @State private var availableModelIDs: Set<String> = [ChatModel.luna.rawValue]

    private var model: ChatModel { state.selectedChatModel }
    var body: some View {
        HStack {
            Menu {
                ForEach(ChatModel.allCases.filter { availableModelIDs.contains($0.rawValue) }) { option in
                    Button {
                        if option.isProOnly && !purchases.isPro {
                            settingsVM.showSubscription = true
                        } else {
                            state.selectedChatModelID = option.rawValue
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(option.title)
                                Text(option.detail).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(option.planLabel).font(.caption2.weight(.bold))
                            if option == model { Image(systemName: "checkmark") }
                            else if option.isProOnly && !purchases.isPro { Image(systemName: "lock.fill") }
                        }
                    }
                }
                if purchases.isPro && !availableModelIDs.contains(where: { $0 != ChatModel.luna.rawValue }) {
                    Text("No additional models are available for this API account.")
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.appPurple)
                        .frame(width: 38, height: 38)
                        .background(Color.appPurpleSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Model").font(.system(size: 11, weight: .medium)).foregroundColor(.appMuted)
                        HStack(spacing: 7) {
                            Text(model.title).font(.system(size: 14, weight: .semibold)).foregroundColor(.appInk)
                            Text(model.planLabel).font(.system(size: 9, weight: .bold)).foregroundColor(.appPurple)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Color.appPurpleSoft).clipShape(Capsule())
                            Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)).foregroundColor(.appMuted)
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Color.appSurface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.appPurple.opacity(0.12), lineWidth: 1))
            }
            .menuStyle(.borderlessButton)

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task {
            do {
                let supported = try await AIProxyService.availableChatModels()
                availableModelIDs = supported
                if !supported.contains(state.selectedChatModelID) {
                    state.selectedChatModelID = ChatModel.luna.rawValue
                }
            } catch {
                // Keep the picker useful while offline or before the function
                // catalogue endpoint is deployed; the server still validates IDs.
                availableModelIDs = Set(ChatModel.allCases.map(\.rawValue))
            }
        }
    }
}
