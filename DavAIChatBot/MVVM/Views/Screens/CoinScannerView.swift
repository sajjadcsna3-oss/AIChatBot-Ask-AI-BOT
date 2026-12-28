//
//  CoinScannerView.swift
//  DavAIChatBot
//
//  Created by Mac Mini on 03/12/2026.
//
// CoinScannerView.swift
// Switches between Live Scan and Result.

import SwiftUI

struct CoinScannerView: View {
    @EnvironmentObject var vm: CoinScannerViewModel
    var body: some View {
        if vm.step == .result, let result = vm.result {
            CoinResultView(result: result)
        } else {
            CoinLiveScanView()
        }
    }
}
