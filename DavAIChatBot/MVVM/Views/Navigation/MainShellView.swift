//
//  MainShellView.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// MainShellView.swift
// Main shell: Sidebar + selected tab.

import SwiftUI

struct MainShellView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settingsVM: SettingsViewModel
    var body: some View {
        ZStack {
            ScreenBackground()
            HStack(spacing: 0) {
                SidebarView()
                Group {
                    if settingsVM.showSubscription {
                        SubscriptionView()
                    } else {
                        switch state.menu {
                        case .chat: ChatTabView()
                        case .tools: ToolsView()
                        case .coinScanner: ProFeatureGate(tool: .coinScanner) { CoinScannerView() }
                        case .pdfScanner: ProFeatureGate(tool: .pdfScanner) { PDFScannerView() }
                        case .history: HistoryView()
                        case .settings: SettingsView()
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
