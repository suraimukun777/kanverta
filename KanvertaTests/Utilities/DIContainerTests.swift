import XCTest
@testable import Kanverta

@MainActor
final class DIContainerTests: XCTestCase {

    private var container: DIContainer!

    override func setUp() async throws {
        try await super.setUp()
        container = DIContainer.shared
        container.resetAll()
    }

    override func tearDown() async throws {
        container.resetAll()
        container = nil
        try await super.tearDown()
    }

    // MARK: - Factory Registration

    func testRegisterAndResolveFactory() {
        container.register(String.self) { "hello" }
        let result = container.resolve(String.self)
        XCTAssertEqual(result, "hello")
    }

    func testFactoryCreatesNewInstanceEachTime() {
        var count = 0
        container.register(Int.self) {
            count += 1
            return count
        }
        let first = container.resolve(Int.self)
        let second = container.resolve(Int.self)
        XCTAssertEqual(first, 1)
        XCTAssertEqual(second, 2)
    }

    // MARK: - Singleton Registration

    func testRegisterSingleton() {
        let instance = NSObject()
        container.registerSingleton(NSObject.self, instance: instance)
        let resolved = container.resolve(NSObject.self)
        XCTAssertTrue(resolved === instance)
    }

    func testSingletonReturnsSameInstance() {
        let instance = NSObject()
        container.registerSingleton(NSObject.self, instance: instance)
        let first = container.resolve(NSObject.self)
        let second = container.resolve(NSObject.self)
        XCTAssertTrue(first === second)
    }

    // MARK: - Lazy Singleton

    func testLazySingletonCreatedOnFirstResolve() {
        var created = false
        container.registerLazySingleton(String.self) {
            created = true
            return "lazy"
        }
        XCTAssertFalse(created)
        let result = container.resolve(String.self)
        XCTAssertTrue(created)
        XCTAssertEqual(result, "lazy")
    }

    func testLazySingletonReturnsSameInstanceAfterFirstResolve() {
        var count = 0
        container.registerLazySingleton(Int.self) {
            count += 1
            return count
        }
        let first = container.resolve(Int.self)
        let second = container.resolve(Int.self)
        XCTAssertEqual(first, 1)
        XCTAssertEqual(second, 1, "Lazy singleton should return cached value")
        XCTAssertEqual(count, 1, "Factory should only be called once")
    }

    // MARK: - resolveOptional

    func testResolveOptionalReturnsNilWhenNotRegistered() {
        let result = container.resolveOptional(Double.self)
        XCTAssertNil(result)
    }

    func testResolveOptionalReturnsSingleton() {
        container.registerSingleton(String.self, instance: "found")
        let result = container.resolveOptional(String.self)
        XCTAssertEqual(result, "found")
    }

    func testResolveOptionalReturnsFactoryResult() {
        container.register(String.self) { "from factory" }
        let result = container.resolveOptional(String.self)
        XCTAssertEqual(result, "from factory")
    }

    func testResolveOptionalLazySingletonCaches() {
        var count = 0
        container.registerLazySingleton(Int.self) {
            count += 1
            return count
        }
        let first = container.resolveOptional(Int.self)
        let second = container.resolveOptional(Int.self)
        XCTAssertEqual(first, 1)
        XCTAssertEqual(second, 1)
    }

    // MARK: - resetAll

    func testResetAllClearsRegistrations() {
        container.register(String.self) { "test" }
        container.registerSingleton(Int.self, instance: 42)

        container.resetAll()

        let stringResult = container.resolveOptional(String.self)
        let intResult = container.resolveOptional(Int.self)
        XCTAssertNil(stringResult)
        XCTAssertNil(intResult)
    }

    // MARK: - Override Registration

    func testRegisterOverwritesPrevious() {
        container.register(String.self) { "first" }
        container.register(String.self) { "second" }
        let result = container.resolve(String.self)
        XCTAssertEqual(result, "second")
    }

    func testSingletonOverwritesFactory() {
        container.register(String.self) { "factory" }
        container.registerSingleton(String.self, instance: "singleton")
        let result = container.resolve(String.self)
        XCTAssertEqual(result, "singleton")
    }

    func testFactoryOverwritesSingleton() {
        container.registerSingleton(String.self, instance: "singleton")
        container.register(String.self) { "factory" }
        let result = container.resolve(String.self)
        XCTAssertEqual(result, "factory")
    }

    // MARK: - Protocol-based Registration

    func testRegisterProtocol() {
        container.register(TestProtocol.self) { MockTestService() }
        let result = container.resolveOptional(TestProtocol.self)
        XCTAssertNotNil(result)
    }
}

// MARK: - Test Mocks

private protocol TestProtocol {
    func doSomething()
}

private final class MockTestService: TestProtocol {
    func doSomething() {}
}
