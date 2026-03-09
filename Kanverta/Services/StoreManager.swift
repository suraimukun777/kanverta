import StoreKit
import OSLog

@MainActor
@Observable
final class StoreManager {
    static let shared = StoreManager()

    private(set) var removeAdsProduct: Product?
    private(set) var isAdFreeUnlocked = false
    private(set) var isPurchasing = false
    private(set) var errorMessage: String?

    private var transactionListener: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?

    private static let maxRetryAttempts = 3

    private init() {
        transactionListener = listenForTransactions()
        Task { await loadProducts() }
        Task { await checkEntitlements() }
    }

    // Note: deinit removed — StoreManager is a singleton (shared) and never deallocated.
    // Accessing @MainActor properties from nonisolated deinit is not allowed in Swift 6.

    // MARK: - Error Handling

    func clearError() {
        errorMessage = nil
    }

    // MARK: - Load Products

    func loadProducts() async {
        do {
            let products = try await Product.products(for: [AppConstants.StoreKit.removeAdsProductID])
            removeAdsProduct = products.first
            errorMessage = nil
        } catch {
            Logger.store.error("Failed to load products: \(error.localizedDescription)")
            errorMessage = String(localized: "store.error.loadFailed")
            scheduleRetry()
        }
    }

    private func scheduleRetry() {
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            for attempt in 1...Self.maxRetryAttempts {
                let delay = UInt64(pow(2.0, Double(attempt))) * 1_000_000_000
                try? await Task.sleep(nanoseconds: delay)

                guard !Task.isCancelled else { return }

                do {
                    let products = try await Product.products(for: [AppConstants.StoreKit.removeAdsProductID])
                    self?.removeAdsProduct = products.first
                    self?.errorMessage = nil
                    Logger.store.info("Product loaded on retry attempt \(attempt)")
                    return
                } catch {
                    Logger.store.warning("Retry attempt \(attempt) failed: \(error.localizedDescription)")
                }
            }

            self?.errorMessage = String(localized: "store.error.loadFailedRetry")
        }
    }

    // MARK: - Purchase

    func purchase() async throws {
        guard let product = removeAdsProduct else {
            errorMessage = String(localized: "store.error.productUnavailable")
            return
        }
        isPurchasing = true
        errorMessage = nil
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                do {
                    let transaction = try checkVerified(verification)
                    await transaction.finish()
                    await checkEntitlements()
                } catch {
                    Logger.store.error("Transaction verification failed: \(error.localizedDescription)")
                    errorMessage = String(localized: "store.error.verificationFailed")
                }
            case .userCancelled:
                break
            case .pending:
                errorMessage = String(localized: "store.error.purchasePending")
            @unknown default:
                break
            }
        } catch let storeError as StoreKitError {
            Logger.store.error("StoreKit purchase error: \(storeError.localizedDescription)")
            errorMessage = String(localized: "store.error.purchaseFailed")
            throw storeError
        }
    }

    // MARK: - Restore

    func restore() async {
        errorMessage = nil
        do {
            try await AppStore.sync()
        } catch {
            Logger.store.error("Restore failed: \(error.localizedDescription)")
            errorMessage = String(localized: "store.error.restoreFailed")
        }
        await checkEntitlements()
    }

    // MARK: - Entitlements

    func checkEntitlements() async {
        var found = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == AppConstants.StoreKit.removeAdsProductID,
               transaction.revocationDate == nil {
                found = true
                break
            }
        }
        isAdFreeUnlocked = found
        AdManager.shared.refreshStatus(isUnlocked: found)
    }

    // MARK: - Transaction Listener

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.checkEntitlements()
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let safe):
            return safe
        }
    }
}

enum StoreError: LocalizedError {
    case failedVerification

    var errorDescription: String? {
        switch self {
        case .failedVerification:
            return String(localized: "error.transactionVerificationFailed")
        }
    }
}
