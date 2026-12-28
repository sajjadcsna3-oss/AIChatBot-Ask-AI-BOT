//
//  SettingsToggleRow.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// SettingsToggleRow.swift
// One toggle row in Sync & Privacy.

import SwiftUI

struct SettingsToggleRow: View {
    let icon: String
    var assetName: String? = nil
    let title: String
    let detail: String
    @Binding var isOn: Bool
    var isDisabled = false

    var body: some View {
        Button {
            guard !isDisabled else { return }
            isOn.toggle()
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    Group {
                        if let assetName {
                            Image(assetName).resizable().scaledToFit().padding(5)
                        } else {
                            Image(systemName: icon).foregroundColor(.appPurple)
                        }
                    }
                    .frame(width: 40, height: 40)
                    .background(Color.appPurpleSoft)
                    .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey(title)).font(.system(size: 16, weight: .semibold)).foregroundColor(.appInk)
                        Text(LocalizedStringKey(detail)).font(.system(size: 13)).foregroundColor(.appMuted).lineLimit(1)
                    }
                    Spacer()
                    ToggleSwitch(isOn: $isOn, isInteractive: false)
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                Divider()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isDisabled ? 0.55 : 1)
        .disabled(isDisabled)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityHint(isDisabled ? "Unavailable" : (isOn ? "Turn off" : "Turn on"))
    }
}
