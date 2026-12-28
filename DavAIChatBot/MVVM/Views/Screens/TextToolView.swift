//
//  TextToolView.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// TextToolView.swift
// Text input + Run + output, for Summarizer / Translator / Grammar Fixer.

import SwiftUI
import AppKit

struct TextToolView: View {
    @EnvironmentObject var toolsVM: ToolsViewModel
    @EnvironmentObject var chatVM: ChatViewModel
    let tool: ToolKind
    @State private var translationLanguage = "Urdu"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .topTrailing) {
                TextEditor(text: $toolsVM.toolInput)
                    .font(.system(size: 15)).frame(height: 140)
                    .padding(8).background(Color.appPurpleSoft.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Button { copy(toolsVM.toolInput) } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.appPurple)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.85))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(toolsVM.toolInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .padding(10)
            }
            HStack(spacing: 12) {
                switch tool {
                case .summarizer:
                    ToolRunButton(title: "Summarize") { toolsVM.runTool(.summarize) }
                case .translator:
                    Picker("Translate to", selection: $translationLanguage) {
                        ForEach(TranslationLanguage.all, id: \.self) { Text(LocalizedStringKey($0)).tag($0) }
                    }
                    .frame(width: 150)
                    ToolRunButton(title: "Translate") { toolsVM.runTool(.translate(translationLanguage)) }
                case .grammarFixer:
                    ToolRunButton(title: "Fix Grammar") { toolsVM.runTool(.fixGrammar) }
                default:
                    ToolRunButton(title: "Send to Chat") { chatVM.send(toolsVM.toolInput) }
                }
            }
            .disabled(toolsVM.isToolRunning)
            if toolsVM.isToolRunning { ProgressView("Working...") }
            if let error = toolsVM.errorMessage {
                Text(error).foregroundColor(.red).font(.system(size: 13))
            }
            if !toolsVM.toolOutput.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    Text(toolsVM.toolOutput).font(.system(size: 15)).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button { copy(toolsVM.toolOutput) } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.appPurple)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                }
                .padding(16).appCard()
            }
        }
        .onAppear {
            toolsVM.toolOutput = ""
            toolsVM.errorMessage = nil
        }
    }

    private func copy(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }
}
