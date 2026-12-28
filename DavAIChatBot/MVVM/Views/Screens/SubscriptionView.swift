import SwiftUI
import StoreKit

struct SubscriptionView: View {
    @EnvironmentObject private var purchases: PurchaseStore
    @EnvironmentObject private var settingsVM: SettingsViewModel
    @Environment(\.dismiss) private var dismiss
    var isSheet = false
    @State private var selectedID: String?
    @State private var showPrivacy = false

    private var selectedProduct: Product? {
        purchases.products.first(where: { $0.id == selectedID }) ?? purchases.products.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    BackButton(isSheet ? "Close" : "Back to Settings") {
                        if isSheet { dismiss() } else { settingsVM.showSubscription = false }
                    }
                    Spacer()
                    Text(purchases.isPro ? "Pro active" : "Free plan")
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(.appPurple)
                }
                TabHeader(icon: "crown.fill", title: "Unlock Pro",
                          subtitle: "Coin identification, PDF insights and AI writing tools.")
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(ToolKind.allCases.filter(\.requiresPro)) { tool in
                        Label(LocalizedStringKey(tool.title), systemImage: "checkmark.circle.fill")
                            .foregroundColor(.appInk)
                    }
                    Text("Free plan includes 10 chat messages per day, saved history, image text extraction and local PDF tools.")
                        .font(.system(size: 13)).foregroundColor(.appMuted)
                }
                .padding(22).frame(maxWidth: .infinity, alignment: .leading).appCard()

                if purchases.isPro {
                    Label("Your Pro tools are unlocked.", systemImage: "checkmark.seal.fill")
                        .foregroundColor(.appGreen)
                    Link("Manage subscription", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
                        .buttonStyle(.borderedProminent).tint(.appPurple)
                } else {
                    if purchases.isLoading {
                        ProgressView("Loading App Store prices...")
                    }
                    ForEach(purchases.products) { product in
                        Button { selectedID = product.id } label: {
                            HStack(spacing: 16) {
                                Image(systemName: selectedProduct?.id == product.id ? "largecircle.fill.circle" : "circle")
                                    .foregroundColor(.appPurple)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(product.displayName).font(.system(size: 18, weight: .semibold))
                                    Text(product.description).font(.system(size: 13)).foregroundColor(.appMuted)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(product.displayPrice).font(.system(size: 22, weight: .bold))
                                    Text("per \(product.billingPeriodText)").font(.system(size: 13)).foregroundColor(.appMuted)
                                }
                            }
                            .foregroundColor(.appInk).padding(20)
                            .frame(maxWidth: .infinity).appCard()
                            .overlay(RoundedRectangle(cornerRadius: 22).stroke(selectedProduct?.id == product.id ? Color.appPurple : Color.clear, lineWidth: 2))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).disabled(purchases.isBusy)
                    }
                    if let error = purchases.productError {
                        Text(error).font(.system(size: 14)).foregroundColor(.appMuted)
                        Button("Retry loading plans") { Task { await purchases.loadProducts() } }
                            .disabled(purchases.isLoading || purchases.isBusy)
                    }
                    if let product = selectedProduct {
                        Button {
                            Task { await purchases.purchase(product) }
                        } label: {
                            HStack {
                                if purchases.isPurchasing { ProgressView().controlSize(.small) }
                                Text("Subscribe — \(product.displayPrice) / \(product.billingPeriodText)")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 50)
                            .background(AppTheme.mainGradient).clipShape(Capsule()).contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(purchases.isBusy || !purchases.canMakePayments || !purchases.hasCheckedEntitlements)
                        if !purchases.canMakePayments {
                            Text("Purchases are disabled for this Apple Account.").foregroundColor(.appMuted)
                        }
                        Text("Payment is charged to your Apple Account. The subscription renews automatically at \(product.displayPrice) per \(product.billingPeriodText) unless canceled at least 24 hours before the current period ends. Manage or cancel in your App Store account settings.")
                            .font(.system(size: 12)).foregroundColor(.appMuted)
                    }
                }
                if let message = purchases.message {
                    Text(message).font(.system(size: 14)).foregroundColor(.appInk).textSelection(.enabled)
                }
                HStack(spacing: 20) {
                    Button(purchases.isRestoring ? "Restoring..." : "Restore Purchases") {
                        Task { await purchases.restore() }
                    }.disabled(purchases.isBusy)
                    Link("Terms of Use", destination: AppConfiguration.termsURL)
                    if let url = AppConfiguration.privacyPolicyURL {
                        Link("Privacy Policy", destination: url)
                    } else {
                        Button("Privacy & Data") { showPrivacy = true }
                    }
                }
                .font(.system(size: 13)).foregroundColor(.appPurple)
            }
            .padding(32).frame(maxWidth: 850)
            .frame(maxWidth: .infinity)
        }
        .background(Color.appSurface)
        .task { await purchases.loadProducts() }
        .onChange(of: purchases.isPro) { _, active in if active && isSheet { dismiss() } }
        .sheet(isPresented: $showPrivacy) {
            VStack(alignment: .leading, spacing: 18) {
                Text("Privacy & Data").font(.title2.bold())
                Text("Messages, requested document text and coin photos are sent to OpenAI to provide AI responses. Coin identification also uses web search. Image text extraction and PDF conversion run on your Mac.")
                Text("When Save chat history is enabled, saved conversations and results are stored on this Mac and synced to Firebase under an anonymous account. You can clear saved history in Settings. Apple processes subscriptions and payments; the app receives purchase status, not your payment card details.")
                Button("Done") { showPrivacy = false }.buttonStyle(.borderedProminent)
            }.padding(28).frame(width: 540)
        }
    }
}
