import SwiftUI
import StoreKit

/// First-launch offer. The full window keeps the app background while the
/// purchase choices stay in a focused card. Users can always continue free.
struct WelcomeProView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var purchases: PurchaseStore
    @State private var selectedID: String?

    private var selectedProduct: Product? {
        purchases.products.first(where: { $0.id == selectedID }) ?? purchases.products.first
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ScreenBackground()
                ScrollView {
                    VStack(spacing: 0) {
                        Spacer(minLength: 32)
                        card
                            .frame(width: min(560, max(440, geometry.size.width - 80)))
                        Spacer(minLength: 32)
                    }
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                }
            }
        }
        .task { await purchases.loadProducts() }
        .onChange(of: purchases.isPro) { _, active in
            if active { continueToApp() }
        }
    }

    private var card: some View {
        VStack(spacing: 18) {
            HStack {
                Image(systemName: "crown.fill")
                    .font(.system(size: 25, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(AppTheme.mainGradient, in: RoundedRectangle(cornerRadius: 17))
                Spacer()
                Button("Continue free") { continueToApp() }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.appMuted)
                    .buttonStyle(.plain)
            }

            VStack(spacing: 8) {
                Text("Unlock your AI toolkit")
                    .font(.system(size: 29, weight: .bold)).foregroundColor(.appInk)
                Text("Get access to \(ToolKind.allCases.filter(\.requiresPro).count) Pro tools and more AI chats.")
                    .font(.system(size: 15)).foregroundColor(.appMuted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 10) {
                benefit("sparkles", "Generate and edit images")
                benefit("doc.text.magnifyingglass", "Scan coins and ask questions about PDFs")
                benefit("waveform", "Voice chat, transcription and AI speech")
                benefit("text.bubble", "Writing, summaries and translation")
            }
            .padding(17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appPurpleSoft.opacity(0.45), in: RoundedRectangle(cornerRadius: 18))

            if purchases.isPro {
                Label("Pro is already active on this Apple Account.", systemImage: "checkmark.seal.fill")
                    .foregroundColor(.appGreen)
                Button("Continue") { continueToApp() }
                    .buttonStyle(.borderedProminent).tint(.appPurple)
            } else {
                if purchases.isLoading { ProgressView("Loading App Store plans...") }
                ForEach(purchases.products) { product in
                    Button { selectedID = product.id } label: {
                        HStack(spacing: 12) {
                            Image(systemName: selectedProduct?.id == product.id ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(Color.appPurple)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(product.displayName).font(.system(size: 15, weight: .semibold))
                                Text(product.description).font(.system(size: 11)).foregroundColor(.appMuted)
                                    .lineLimit(2)
                            }
                            Spacer()
                            Text(product.displayPrice + " / " + product.billingPeriodText)
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundColor(.appInk)
                        .padding(13)
                        .background(Color.appSurface, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14)
                            .stroke(selectedProduct?.id == product.id ? Color.appPurple : Color.appPurple.opacity(0.12), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .disabled(purchases.isBusy)
                }
                if let product = selectedProduct {
                    Button {
                        Task { await purchases.purchase(product) }
                    } label: {
                        HStack {
                            if purchases.isPurchasing { ProgressView().controlSize(.small) }
                            Text("Continue with Pro — \(product.displayPrice)")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 48)
                        .background(AppTheme.mainGradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(purchases.isBusy || !purchases.canMakePayments || !purchases.hasCheckedEntitlements)
                    Text("Renews at \(product.displayPrice) per \(product.billingPeriodText) unless canceled. Manage or cancel in your Apple Account subscriptions.")
                        .font(.system(size: 11)).foregroundColor(.appMuted)
                        .multilineTextAlignment(.center)
                }
                if let error = purchases.productError {
                    Text(error).font(.system(size: 12)).foregroundColor(.red)
                    Button("Retry loading plans") { Task { await purchases.loadProducts() } }
                }
            }
            if let message = purchases.message {
                Text(message).font(.system(size: 12)).foregroundColor(.appInk)
            }
            HStack(spacing: 16) {
                Button(purchases.isRestoring ? "Restoring..." : "Restore Purchases") {
                    Task { await purchases.restore() }
                }
                .disabled(purchases.isBusy)
                Link("Terms", destination: AppConfiguration.termsURL)
                if let url = AppConfiguration.privacyPolicyURL { Link("Privacy", destination: url) }
            }
            .font(.system(size: 12)).foregroundColor(.appPurple)
            .buttonStyle(.plain)
        }
        .padding(25)
        .background(Color.appSurface, in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color.appPurple.opacity(0.1)))
        .shadow(color: Color.appPurple.opacity(0.12), radius: 24, y: 12)
    }

    private func benefit(_ icon: String, _ title: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.appInk)
            .labelStyle(.titleAndIcon)
    }

    private func continueToApp() {
        state.phase = .onboarding
    }
}
