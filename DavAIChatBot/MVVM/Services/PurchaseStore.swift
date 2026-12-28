import Foundation
import StoreKit
import Combine

/// Pro is derived only from Apple's verified entitlements, never from UserDefaults.
@MainActor
final class PurchaseStore: ObservableObject {
    static let shared = PurchaseStore()

    @Published private(set) var products: [Product] = []
    @Published private(set) var activeProductIDs: Set<String> = []
    @Published private(set) var hasCheckedEntitlements = false
    @Published private(set) var isLoading = false
    @Published private(set) var isPurchasing = false
    @Published private(set) var isRestoring = false
    @Published private(set) var message: String?
    @Published private(set) var productError: String?

    var isPro: Bool { !activeProductIDs.isEmpty }
    var isBusy: Bool { isPurchasing || isRestoring }
    var canMakePayments: Bool { AppStore.canMakePayments }
    var configuredIDs: Set<String> { Set(AppConfiguration.proProductIDs) }
    private var updatesTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?
    private var expiryTask: Task<Void, Never>?
    private var refreshRequested = false
    private var finishedTransactionIDs: Set<UInt64> = []

    func start() async {
        if updatesTask == nil {
            updatesTask = Task { [weak self] in
                for await result in Transaction.updates {
                    guard !Task.isCancelled, let self else { return }
                    guard case .verified(let transaction) = result else {
                        self.message = "A purchase could not be verified. Please restore purchases or try again."
                        continue
                    }
                    guard self.configuredIDs.contains(transaction.productID) else { continue }
                    await self.refreshEntitlements()
                    await self.finishOnce(transaction)
                }
            }
        }
        await refreshEntitlements()
        await loadProducts()
    }

    func loadProducts() async {
        guard !isLoading else { return }
        isLoading = true
        productError = nil
        defer { isLoading = false }
        guard !configuredIDs.isEmpty else {
            products = []
            productError = "Subscriptions are not available yet. Please try again later."
            return
        }
        do {
            let fetched = try await Product.products(for: configuredIDs)
            products = fetched.filter { $0.type == .autoRenewable }.sorted {
                let ids = AppConfiguration.proProductIDs
                return (ids.firstIndex(of: $0.id) ?? 0) < (ids.firstIndex(of: $1.id) ?? 0)
            }
            if products.isEmpty {
                productError = "Subscriptions are currently unavailable in the App Store. Please try again later."
            } else if products.count != configuredIDs.count {
                productError = "Some plans are temporarily unavailable. You can choose an available plan below."
            }
        } catch {
            products = []
            productError = "Could not load App Store prices. Check your connection and retry."
        }
    }

    func refreshEntitlements() async {
        refreshRequested = true
        if let refreshTask { await refreshTask.value; return }
        let task = Task<Void, Never> { [weak self] in
            guard let self else { return }
            repeat {
                self.refreshRequested = false
                await self.readEntitlements()
            } while self.refreshRequested
        }
        refreshTask = task
        await task.value
        refreshTask = nil
    }

    private func readEntitlements() async {
        var ids = Set<String>()
        var nextCheck: Date?
        // StoreKit includes subscriptions in billing grace period here. Do not
        // discard those solely because their original expirationDate has passed.
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  configuredIDs.contains(transaction.productID),
                  transaction.productType == .autoRenewable,
                  transaction.revocationDate == nil, !transaction.isUpgraded else { continue }
            ids.insert(transaction.productID)
            if let date = transaction.expirationDate, date > Date() {
                nextCheck = min(nextCheck ?? date, date)
            }
        }
        activeProductIDs = ids
        hasCheckedEntitlements = true
        expiryTask?.cancel()
        // Updates + foreground refresh cover external purchases and revocations;
        // this boundary check also handles an app left open across expiration.
        let delay = max(1, min(300, (nextCheck?.timeIntervalSinceNow ?? 300) + 1))
        expiryTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            await self?.refreshEntitlements()
        }
    }

    func purchase(_ product: Product) async {
        guard !isBusy, configuredIDs.contains(product.id), product.type == .autoRenewable else { return }
        guard AppStore.canMakePayments else {
            message = "Purchases are disabled for this App Store account."
            return
        }
        isPurchasing = true
        message = nil
        defer { isPurchasing = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                guard case .verified(let transaction) = result,
                      configuredIDs.contains(transaction.productID) else {
                    message = "The purchase could not be verified. Pro access has not been enabled. Try Restore Purchases."
                    return
                }
                await refreshEntitlements()
                await finishOnce(transaction)
                message = isPro ? "Pro is active. Thank you!" : "Your purchase is processing. Please try Restore Purchases shortly."
            case .pending:
                message = "Your purchase is awaiting approval. Pro will unlock automatically after Apple confirms it."
            case .userCancelled:
                break
            @unknown default:
                message = "The purchase has not completed. Please try again."
            }
        } catch StoreKitError.userCancelled {
            // Closing Apple's purchase sheet is an expected user action.
        } catch {
            message = "The purchase could not be completed. \(error.localizedDescription)"
        }
    }

    func restore() async {
        guard !isBusy else { return }
        isRestoring = true
        message = nil
        defer { isRestoring = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            message = isPro ? "Your Pro subscription has been restored." : "No active Pro subscription was found for this Apple Account."
        } catch {
            message = "Purchases could not be restored. \(error.localizedDescription)"
        }
    }

    func requireAccess(to tool: ToolKind) throws {
        guard !tool.requiresPro || isPro else {
            throw ChatError.api("\(tool.title) is included with Pro. Open Plans to subscribe or restore your purchase.")
        }
    }

    private func finishOnce(_ transaction: Transaction) async {
        guard finishedTransactionIDs.insert(transaction.id).inserted else { return }
        await transaction.finish()
    }
}

extension Product {
    var billingPeriodText: String {
        guard let period = subscription?.subscriptionPeriod else { return "" }
        let unit: String
        switch period.unit {
        case .day: unit = period.value == 1 ? "day" : "days"
        case .week: unit = period.value == 1 ? "week" : "weeks"
        case .month: unit = period.value == 1 ? "month" : "months"
        case .year: unit = period.value == 1 ? "year" : "years"
        @unknown default: return "subscription period"
        }
        return period.value == 1 ? unit : "\(period.value) \(unit)"
    }
}
