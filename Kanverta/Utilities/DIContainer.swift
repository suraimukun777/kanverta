import Foundation
import OSLog

/// Simple dependency injection container using the service locator pattern.
/// Supports singleton and factory registrations with thread-safe access.
@MainActor
final class DIContainer {
    static let shared = DIContainer()

    private var singletons: [String: Any] = [:]
    private var factories: [String: () -> Any] = [:]
    private var lazySingletonKeys: Set<String> = []

    private init() {}

    // MARK: - Registration

    /// Register a factory that creates a new instance each time `resolve` is called.
    func register<T>(_ type: T.Type, factory: @escaping () -> T) {
        let key = String(describing: type)
        factories[key] = factory
        singletons.removeValue(forKey: key)
    }

    /// Register a pre-built singleton instance.
    func registerSingleton<T>(_ type: T.Type, instance: T) {
        let key = String(describing: type)
        singletons[key] = instance
        factories.removeValue(forKey: key)
    }

    /// Register a factory whose result is cached as a singleton on first resolve.
    func registerLazySingleton<T>(_ type: T.Type, factory: @escaping () -> T) {
        let key = String(describing: type)
        factories[key] = factory
        // Mark that this should become a singleton on first resolution
        singletons.removeValue(forKey: key)
        // Store a special wrapper so resolve() knows to cache
        lazySingletonKeys.insert(key)
    }

    // MARK: - Resolution

    /// Resolve a dependency. Fatal error if the type has not been registered.
    func resolve<T>(_ type: T.Type) -> T {
        let key = String(describing: type)

        // Check singletons first
        if let instance = singletons[key] as? T {
            return instance
        }

        // Check factories
        if let factory = factories[key] {
            guard let instance = factory() as? T else {
                fatalError("DIContainer: Factory for \(key) returned unexpected type")
            }

            // Cache if this is a lazy singleton
            if lazySingletonKeys.contains(key) {
                singletons[key] = instance
                factories.removeValue(forKey: key)
                lazySingletonKeys.remove(key)
            }

            return instance
        }

        Logger.app.error("DIContainer: No registration found for \(key)")
        fatalError("DIContainer: No registration found for \(key)")
    }

    /// Optionally resolve a dependency. Returns nil if not registered.
    func resolveOptional<T>(_ type: T.Type) -> T? {
        let key = String(describing: type)

        if let instance = singletons[key] as? T {
            return instance
        }

        if let factory = factories[key] {
            guard let instance = factory() as? T else { return nil }

            if lazySingletonKeys.contains(key) {
                singletons[key] = instance
                factories.removeValue(forKey: key)
                lazySingletonKeys.remove(key)
            }

            return instance
        }

        return nil
    }

    // MARK: - Reset (for testing)

    /// Remove all registrations. Intended for use in tests only.
    func resetAll() {
        singletons.removeAll()
        factories.removeAll()
        lazySingletonKeys.removeAll()
    }

}
