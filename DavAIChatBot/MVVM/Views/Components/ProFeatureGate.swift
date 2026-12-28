import SwiftUI

struct ProBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "crown.fill")
            Text("PRO")
                .lineLimit(1)
        }
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(.appPurple)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.appPurpleSoft).clipShape(Capsule())
    }
}

struct ProFeatureGate<Content: View>: View {
    @EnvironmentObject private var purchases: PurchaseStore
    let tool: ToolKind
    @ViewBuilder var content: () -> Content
    @State private var showPlans = false

    var body: some View {
        Group {
            if !tool.requiresPro || purchases.isPro {
                content()
            } else if !purchases.hasCheckedEntitlements {
                ProgressView("Checking your subscription...")
            } else {
                VStack(spacing: 18) {
                    Image(tool.assetName).resizable().scaledToFit().frame(width: 72, height: 72)
                    ProBadge()
                    Text(LocalizedStringKey(tool.title)).font(.system(size: 28, weight: .bold)).foregroundColor(.appInk)
                    Text("Unlock \(tool.title) and all Pro tools with a subscription.")
                        .foregroundColor(.appMuted).multilineTextAlignment(.center)
                    PrimaryButton(title: "View Pro Plans", width: 220) { showPlans = true }
                    Button("Restore Purchases") { Task { await purchases.restore() } }
                        .disabled(purchases.isBusy)
                    if let message = purchases.message {
                        Text(message).font(.system(size: 13)).foregroundColor(.appMuted)
                    }
                }
                .padding(32).frame(maxWidth: 500).appCard().padding(30)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .sheet(isPresented: $showPlans) {
            SubscriptionView(isSheet: true).frame(width: 760, height: 720)
        }
    }
}
