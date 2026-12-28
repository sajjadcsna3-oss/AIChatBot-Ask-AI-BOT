//
//  ToolsPickerView.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// ToolsPickerView.swift
// Onboarding step 3: Choose your tools.

import SwiftUI

struct ToolsPickerView: View {
    @EnvironmentObject var state: AppState
    let onContinue: () -> Void

    var body: some View {
        OnboardingShell(step: 3, title: "Choose your tools",
                        subtitle: "These tools will appear in the Tools tab.",
                        buttonTitle: "Continue", action: onContinue) {
            ForEach(ToolKind.allCases) { tool in
                HStack {
                    HStack(spacing: 0) {
                        Text(LocalizedStringKey(tool.title))
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.appInk)
                        Text(" — ")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.appInk)
                        Text(LocalizedStringKey(tool.subtitle))
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.appInk)
                    }
                    Spacer()
                    if let index = ToolKind.allCases.firstIndex(of: tool) {
                        ToggleSwitch(isOn: $state.enabledTools[index])
                    }
                }
                .padding(.horizontal, 26)
                .frame(maxWidth: .infinity, minHeight: 68)
                .appCard()
            }
        }
    }
}
