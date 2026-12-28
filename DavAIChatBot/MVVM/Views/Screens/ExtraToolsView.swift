import SwiftUI
import AppKit
import PDFKit
import Vision
import CoreImage
import UniformTypeIdentifiers
import AVFoundation

@MainActor
struct ExtraToolsView: View {
    let tool: ToolKind
    @State private var prompt = ""
    @State private var resultText = ""
    @State private var resultImage: NSImage?
    @State private var resultAudio: Data?
    @State private var selectedFiles: [URL] = []
    @State private var pageRange = "1-2"
    @State private var isWorking = false
    @State private var message = ""
    @State private var player: AVAudioPlayer?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(instructions).foregroundStyle(.secondary)
                if tool == .imageGenerator || tool == .photoEditor || tool == .textToSpeech {
                    TextEditor(text: $prompt)
                        .frame(height: 110)
                        .padding(8)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.gray.opacity(0.3)))
                    Text(tool == .textToSpeech ? "AI-generated voice" : "Describe what you want")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if tool == .photoEditor || tool == .backgroundRemover || tool == .audioToText || tool == .pdfMergeSplit {
                    Button("Choose \(tool == .pdfMergeSplit ? "PDF files" : tool == .audioToText ? "recording" : "photo")") { chooseFiles() }
                    ForEach(selectedFiles, id: \.self) { url in Text(url.lastPathComponent).font(.caption) }
                }
                if tool == .pdfMergeSplit {
                    TextField("Pages to extract, e.g. 1-3,5", text: $pageRange)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Button("Merge PDFs") { mergePDFs() }.disabled(selectedFiles.isEmpty || isWorking)
                        Button("Extract Pages") { extractPages() }.disabled(selectedFiles.count != 1 || isWorking)
                    }
                } else {
                    Button(isWorking ? "Working…" : actionTitle) { Task { await run() } }
                        .disabled(isWorking || !canRun)
                }
                if !message.isEmpty { Text(message).foregroundStyle(message.hasPrefix("Saved") ? .green : .red) }
                if let resultImage {
                    Image(nsImage: resultImage).resizable().scaledToFit().frame(maxWidth: 460, maxHeight: 360)
                    Button("Save Image") { saveImage(resultImage) }
                }
                if !resultText.isEmpty {
                    TextEditor(text: $resultText).frame(height: 220)
                    Button("Copy Text") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(resultText, forType: .string) }
                }
                if let resultAudio {
                    HStack {
                        Button("Play") { play(resultAudio) }
                        Button("Save MP3") { saveData(resultAudio, name: "AI-Voice.mp3", type: .mp3) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var instructions: String {
        switch tool {
        case .imageGenerator: return "Describe an image. A generated image will appear below."
        case .backgroundRemover: return "Choose a photo. The subject is separated locally on your Mac."
        case .photoEditor: return "Choose a photo and describe the change you want."
        case .audioToText: return "Choose a short M4A, MP3, WAV, or MP4 recording (up to 2 MB)."
        case .textToSpeech: return "Enter text to hear it in an AI voice (up to 3,000 characters)."
        case .pdfMergeSplit: return "Choose PDFs to combine, or one PDF and page numbers to extract."
        default: return ""
        }
    }
    private var actionTitle: String {
        switch tool {
        case .imageGenerator: return "Generate Image"
        case .backgroundRemover: return "Remove Background"
        case .photoEditor: return "Edit Photo"
        case .audioToText: return "Transcribe Audio"
        case .textToSpeech: return "Create Voice"
        default: return "Run"
        }
    }
    private var canRun: Bool {
        switch tool {
        case .imageGenerator, .textToSpeech: return !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .photoEditor: return !selectedFiles.isEmpty && !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default: return !selectedFiles.isEmpty
        }
    }
    private func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = tool == .pdfMergeSplit ? [.pdf] : tool == .audioToText ? [.mpeg4Audio, .mp3, .wav, .mpeg4Movie] : [.png, .jpeg, .heic]
        panel.allowsMultipleSelection = tool == .pdfMergeSplit
        if panel.runModal() == .OK { selectedFiles = panel.urls; message = "" }
    }
    private func run() async {
        isWorking = true; message = ""; resultText = ""; resultImage = nil; resultAudio = nil
        defer { isWorking = false }
        do {
            if tool == .backgroundRemover {
                let url = selectedFiles[0]
                let handler = VNImageRequestHandler(url: url)
                let request = VNGenerateForegroundInstanceMaskRequest()
                try handler.perform([request])
                guard let observation = request.results?.first,
                      let source = CIImage(contentsOf: url) else { throw ChatError.api("Could not find a clear foreground subject.") }
                let pixelBuffer = try observation.generateMaskedImage(ofInstances: observation.allInstances, from: handler, croppedToInstancesExtent: false)
                let image = CIImage(cvPixelBuffer: pixelBuffer)
                let context = CIContext()
                guard let cgImage = context.createCGImage(image, from: source.extent) else { throw ChatError.api("Could not create the transparent image.") }
                resultImage = NSImage(cgImage: cgImage, size: source.extent.size)
                return
            }
            var body: [String: Any] = [:]
            switch tool {
            case .imageGenerator:
                body = ["operation": "imageGenerate", "prompt": prompt]
            case .photoEditor:
                guard let data = NSImage(contentsOf: selectedFiles[0])?.tiffRepresentation,
                      let bitmap = NSBitmapImageRep(data: data),
                      let png = bitmap.representation(using: .png, properties: [:]), png.count <= 2_000_000 else {
                    throw ChatError.api("Choose a smaller photo (under 2 MB).")
                }
                body = ["operation": "imageEdit", "prompt": prompt, "image": png.base64EncodedString()]
            case .audioToText:
                let data = try Data(contentsOf: selectedFiles[0])
                guard data.count <= 2_000_000 else { throw ChatError.api("Choose a recording under 2 MB.") }
                body = ["operation": "transcribe", "audio": data.base64EncodedString(), "filename": selectedFiles[0].lastPathComponent]
            case .textToSpeech:
                body = ["operation": "speech", "text": prompt]
            default: return
            }
            let (content, _, _) = try await AIProxyService.send(body, timeout: 180)
            if tool == .audioToText { resultText = content }
            else if tool == .textToSpeech { resultAudio = Data(base64Encoded: content) }
            else if let data = Data(base64Encoded: content), let image = NSImage(data: data) { resultImage = image }
            else { throw ChatError.api("The AI service returned an invalid file.") }
        } catch { message = error.localizedDescription }
    }
    private func saveImage(_ image: NSImage) {
        guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { message = "Could not encode image."; return }
        saveData(png, name: "AI-Image.png", type: .png)
    }
    private func saveData(_ data: Data, name: String, type: UTType) {
        let panel = NSSavePanel(); panel.allowedContentTypes = [type]; panel.nameFieldStringValue = name
        if panel.runModal() == .OK, let url = panel.url {
            do { try data.write(to: url, options: .atomic); message = "Saved \(url.lastPathComponent)." }
            catch { message = error.localizedDescription }
        }
    }
    private func play(_ data: Data) {
        do { player = try AVAudioPlayer(data: data); player?.play() }
        catch { message = error.localizedDescription }
    }
    private func mergePDFs() {
        guard selectedFiles.count > 0 else { return }
        let result = PDFDocument()
        for url in selectedFiles {
            guard let source = PDFDocument(url: url), !source.isLocked else { message = "Could not open \(url.lastPathComponent)."; return }
            for index in 0..<source.pageCount { if let page = source.page(at: index) { result.insert(page, at: result.pageCount) } }
        }
        savePDF(result, name: "Merged.pdf")
    }
    private func extractPages() {
        guard let sourceURL = selectedFiles.first, let source = PDFDocument(url: sourceURL), !source.isLocked else { message = "Could not open the PDF."; return }
        var indexes = Set<Int>()
        for part in pageRange.split(separator: ",") {
            let ends = part.split(separator: "-", omittingEmptySubsequences: false).map { Int($0.trimmingCharacters(in: .whitespaces)) }
            if ends.count == 1, let value = ends[0], value > 0, value <= source.pageCount { indexes.insert(value - 1) }
            else if ends.count == 2, let first = ends[0], let last = ends[1], first > 0, last >= first, last <= source.pageCount {
                for value in first...last { indexes.insert(value - 1) }
            } else { message = "Enter valid pages, e.g. 1-3,5."; return }
        }
        guard !indexes.isEmpty else { message = "Enter pages to extract."; return }
        let result = PDFDocument()
        for index in indexes.sorted() { if let page = source.page(at: index) { result.insert(page, at: result.pageCount) } }
        savePDF(result, name: "Extracted-Pages.pdf")
    }
    private func savePDF(_ document: PDFDocument, name: String) {
        let panel = NSSavePanel(); panel.allowedContentTypes = [.pdf]; panel.nameFieldStringValue = name
        if panel.runModal() == .OK, let url = panel.url {
            message = document.write(to: url) ? "Saved \(document.pageCount)-page PDF." : "Could not save the PDF."
        }
    }
}
