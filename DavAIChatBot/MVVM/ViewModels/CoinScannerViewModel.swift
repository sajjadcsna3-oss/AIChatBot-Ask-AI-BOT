//
//   CoinScannerViewModel.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//

// CoinScannerViewModel.swift
// Flow: front -> back -> result. Photo from file picker.
// The back photo is optional and can improve identification confidence.

import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers
@MainActor
final class CoinScannerViewModel: ObservableObject {
    enum CoinStep { case front, back, result }

    @Published var step: CoinStep = .front
    @Published var frontImage: NSImage?
    @Published var backImage: NSImage?
    @Published var isScanning = false
    @Published var scanProgress: Double = 0
    @Published var result: CoinResult?
    @Published var errorMessage: String?
    @Published var showCamera = false
    private var cameraForFront = true
    private let appState: AppState

    init(appState: AppState) { self.appState = appState }

    var frontDone: Bool { frontImage != nil }
    var backDone: Bool { backImage != nil }

    func pickPhoto(forFront: Bool) {
        guard !isScanning else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg]
        panel.allowsMultipleSelection = false
        panel.message = forFront ? "Choose the FRONT of the coin" : "Choose the BACK of the coin"
        panel.begin { [weak self] response in
            guard let self, response == .OK, let url = panel.url,
                  let image = NSImage(contentsOf: url) else { return }
            Task { @MainActor in
                if forFront { self.frontImage = image } else { self.backImage = image }
                self.step = forFront ? .front : .back
                self.errorMessage = nil
            }
        }
    }

    func capturePhoto(forFront: Bool) {
        guard !isScanning else { return }
        cameraForFront = forFront
        showCamera = true
    }

    func useCapturedPhoto(_ image: NSImage) {
        guard !isScanning else { return }
        if cameraForFront { frontImage = image; step = .front }
        else { backImage = image; step = .back }
        errorMessage = nil
    }

    func goToBack() {
        guard frontDone else {
            errorMessage = "First scan the front of the coin."
            return
        }
        step = .back
    }

    func identify() {
        guard !isScanning else { return }
        guard frontDone, let front = frontImage else {
            errorMessage = "First scan the front of the coin."
            return
        }
        isScanning = true
        scanProgress = 0
        errorMessage = nil
        let back = backImage
        Task {
            // Vision and reference lookup can take several seconds; keep progress moving without claiming early completion.
            let progressTask = Task {
                for i in 1...220 {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    if Task.isCancelled { break }
                    scanProgress = min(0.94, Double(i) / 235)
                }
            }
            do {
                let res = try await CoinScannerService.identify(front: front, back: back)
                progressTask.cancel()
                result = res
                appState.toolsRun += 1
                scanProgress = 1
                isScanning = false
                step = .result
            } catch {
                progressTask.cancel()
                errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                isScanning = false
                scanProgress = 0
            }
        }
    }

    func scanAnother() {
        guard !isScanning else { return }
        frontImage = nil
        backImage = nil
        result = nil
        scanProgress = 0
        errorMessage = nil
        step = .front
    }
}
