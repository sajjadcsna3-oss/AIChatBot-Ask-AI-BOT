import SwiftUI
import Combine
import PDFKit
import UniformTypeIdentifiers

@MainActor
final class PDFConverterViewModel: ObservableObject {
    @Published var imageURLs: [URL] = []
    @Published var pdfURL: URL?
    @Published var isWorking = false
    @Published var message: String?
    @Published var errorMessage: String?

    func chooseImages() {
        guard !isWorking else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff]
        panel.allowsMultipleSelection = true
        panel.message = "Choose images in page order"
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            self?.imageURLs = panel.urls
            self?.message = nil
            self?.errorMessage = nil
        }
    }

    func choosePDF() {
        guard !isWorking else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            self?.pdfURL = panel.url
            self?.message = nil
            self?.errorMessage = nil
        }
    }

    func imagesToPDF() {
        guard !isWorking, !imageURLs.isEmpty else { return }
        isWorking = true
        errorMessage = nil
        let document = PDFDocument()
        for url in imageURLs {
            guard let image = NSImage(contentsOf: url), let page = PDFPage(image: image) else {
                errorMessage = "Could not read \(url.lastPathComponent)."
                isWorking = false
                return
            }
            document.insert(page, at: document.pageCount)
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "Converted-Images.pdf"
        panel.begin { [weak self] response in
            defer { self?.isWorking = false }
            guard response == .OK, let url = panel.url else { return }
            if document.write(to: url) { self?.message = "Saved \(document.pageCount)-page PDF." }
            else { self?.errorMessage = "Could not save the PDF." }
        }
    }

    func pdfToText() {
        guard !isWorking, let pdfURL else { return }
        isWorking = true
        errorMessage = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            let text = await PDFService.extractTextWithOCR(from: pdfURL)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else {
                self.errorMessage = "No readable text was found in this PDF."
                self.isWorking = false
                return
            }
            self.saveText(text, source: pdfURL)
        }
    }

    private func saveText(_ text: String, source pdfURL: URL) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "This PDF has no readable text."
            isWorking = false
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = pdfURL.deletingPathExtension().lastPathComponent + ".txt"
        panel.begin { [weak self] response in
            defer { self?.isWorking = false }
            guard response == .OK, let url = panel.url else { return }
            do {
                try text.write(to: url, atomically: true, encoding: .utf8)
                self?.message = "Saved extracted text."
            } catch { self?.errorMessage = error.localizedDescription }
        }
    }
}

struct PDFConverterView: View {
    @StateObject private var vm = PDFConverterViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Images to PDF").font(.system(size: 18, weight: .bold)).foregroundColor(.appInk)
            Text("Choose one or more images. Each image becomes a page.")
                .font(.system(size: 14)).foregroundColor(.appMuted)
            HStack {
                ToolRunButton(title: "Choose Images") { vm.chooseImages() }
                Text(vm.imageURLs.isEmpty ? "No images selected" : "\(vm.imageURLs.count) images selected")
                    .foregroundColor(.appMuted)
                Spacer()
                ToolRunButton(title: "Save PDF") { vm.imagesToPDF() }
                    .disabled(vm.imageURLs.isEmpty || vm.isWorking)
            }
            Divider()
            Text("PDF to Text").font(.system(size: 18, weight: .bold)).foregroundColor(.appInk)
            Text("Extract selectable text from an existing PDF.")
                .font(.system(size: 14)).foregroundColor(.appMuted)
            HStack {
                ToolRunButton(title: "Choose PDF") { vm.choosePDF() }
                Text(vm.pdfURL?.lastPathComponent ?? "No PDF selected")
                    .lineLimit(1).foregroundColor(.appMuted)
                Spacer()
                ToolRunButton(title: "Save Text") { vm.pdfToText() }
                    .disabled(vm.pdfURL == nil || vm.isWorking)
            }
            if vm.isWorking { ProgressView("Converting...") }
            if let message = vm.message { Text(message).foregroundColor(.appGreen) }
            if let error = vm.errorMessage { Text(error).foregroundColor(.red) }
        }
        .padding(20).appCard()
    }
}
