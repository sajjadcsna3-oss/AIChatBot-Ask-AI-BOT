//
//  ToolItem.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// ToolItem.swift
// The 8 cards on the Tools screen. Plain data only.

import SwiftUI

enum TranslationLanguage {
    /// Supported target languages exposed by the Translator picker.
    static let all = [
        "English", "Urdu", "Arabic", "Hindi", "Spanish", "French", "German", "Italian",
        "Portuguese", "Turkish", "Chinese (Simplified)", "Chinese (Traditional)", "Japanese",
        "Korean", "Russian", "Bengali", "Punjabi", "Persian", "Indonesian", "Malay",
        "Vietnamese", "Thai", "Tamil", "Telugu", "Marathi", "Gujarati", "Kannada",
        "Malayalam", "Nepali", "Sinhala", "Pashto", "Dari", "Hebrew", "Dutch", "Polish",
        "Ukrainian", "Romanian", "Greek", "Czech", "Hungarian", "Swedish", "Danish",
        "Norwegian", "Finnish", "Bulgarian", "Serbian", "Croatian", "Slovak", "Filipino",
        "Swahili", "Afrikaans", "Amharic", "Somali"
    ]
}

enum ToolKind: String, CaseIterable, Identifiable {
    case coinScanner, pdfScanner, summarizer, translator
    case grammarFixer, voiceChat, imageToText, exportPDF, pdfConverter
    case imageGenerator, backgroundRemover, photoEditor, audioToText, textToSpeech, pdfMergeSplit

    var id: String { rawValue }

    var requiresPro: Bool {
        switch self {
        case .coinScanner, .pdfScanner, .summarizer, .translator, .grammarFixer, .voiceChat: return true
        case .imageToText, .exportPDF, .pdfConverter: return false
        case .imageGenerator, .photoEditor, .audioToText, .textToSpeech: return true
        case .backgroundRemover, .pdfMergeSplit: return false
        }
    }

    var title: String {
        switch self {
        case .coinScanner: return "Coin Scanner"
        case .pdfScanner: return "PDF Scanner"
        case .summarizer: return "Summarizer"
        case .translator: return "Translator"
        case .grammarFixer: return "Grammar Fixer"
        case .voiceChat: return "Voice Chat"
        case .imageToText: return "Image-to-Text"
        case .exportPDF: return "Export PDF"
        case .pdfConverter: return "PDF Converter"
        case .imageGenerator: return "Image Generator"
        case .backgroundRemover: return "Background Remover"
        case .photoEditor: return "Photo Editor"
        case .audioToText: return "Audio to Text"
        case .textToSpeech: return "Text to Speech"
        case .pdfMergeSplit: return "PDF Merge & Split"
        }
    }

    var subtitle: String {
        switch self {
        case .coinScanner: return "Scan a coin, get value and details"
        case .pdfScanner: return "Summary and questions from a PDF"
        case .summarizer: return "Short summary of long text"
        case .translator: return "Translate between 50+ languages"
        case .grammarFixer: return "Fix grammar and improve writing"
        case .voiceChat: return "Talk with AI by voice"
        case .imageToText: return "Extract text from an image"
        case .exportPDF: return "Export any chat as PDF"
        case .pdfConverter: return "Convert images to PDF or PDF to text"
        case .imageGenerator: return "Create an image from your description"
        case .backgroundRemover: return "Save a photo with a transparent background"
        case .photoEditor: return "Change a photo with written instructions"
        case .audioToText: return "Turn a recording into editable text"
        case .textToSpeech: return "Listen to text in an AI voice"
        case .pdfMergeSplit: return "Combine PDFs or extract selected pages"
        }
    }

    var icon: String {
        switch self {
        case .coinScanner: return "circle.grid.2x2.fill"
        case .pdfScanner: return "doc.text.fill"
        case .summarizer: return "list.bullet.rectangle"
        case .translator: return "a.square.fill"
        case .grammarFixer: return "a.magnify"
        case .voiceChat: return "mic.fill"
        case .imageToText: return "photo.fill"
        case .exportPDF: return "square.and.arrow.down.fill"
        case .pdfConverter: return "doc.on.doc.fill"
        case .imageGenerator: return "paintbrush.pointed.fill"
        case .backgroundRemover: return "person.crop.rectangle.stack.fill"
        case .photoEditor: return "photo.badge.checkmark"
        case .audioToText: return "waveform.badge.mic"
        case .textToSpeech: return "speaker.wave.2.fill"
        case .pdfMergeSplit: return "square.stack.3d.up.fill"
        }
    }

    var assetName: String {
        switch self {
        case .coinScanner: return "CoinIcon"
        case .pdfScanner: return "PdfIcon"
        case .summarizer: return "AiIcon"
        case .translator: return "TranslatorIcon"
        case .grammarFixer: return "GrammarIcon"
        case .voiceChat: return "VoiceIcon"
        case .imageToText: return "ImageIcon"
        case .exportPDF: return "ExportIcon"
        case .pdfConverter: return "ConverterIcon"
        case .imageGenerator: return "ImageGeneratorIcon"
        case .backgroundRemover: return "BackgroundRemoverIcon"
        case .photoEditor: return "PhotoEditorIcon"
        case .audioToText: return "AudioToTextIcon"
        case .textToSpeech: return "TextToSpeechIcon"
        case .pdfMergeSplit: return "PDFMergeSplitIcon"
        }
    }

    var tint: Color {
        switch self {
        case .coinScanner: return .orange
        case .pdfScanner: return .red
        case .summarizer: return .blue
        case .translator: return .purple
        case .grammarFixer: return .green
        case .voiceChat: return .purple
        case .imageToText: return .teal
        case .exportPDF: return .orange
        case .pdfConverter: return .blue
        case .imageGenerator: return .purple
        case .backgroundRemover: return .teal
        case .photoEditor: return .orange
        case .audioToText: return .blue
        case .textToSpeech: return .purple
        case .pdfMergeSplit: return .green
        }
    }
}
