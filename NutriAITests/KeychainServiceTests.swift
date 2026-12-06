import Security
import XCTest
@testable import NutriAI

final class KeychainServiceTests: XCTestCase {
    private var keychain: KeychainService!

    override func setUp() {
        super.setUp()
        keychain = KeychainService(
            service: "com.nutriai.tests.keychain.\(UUID().uuidString)",
            account: "test_gemini_key"
        )
    }

    override func tearDown() {
        try? keychain.deleteAPIKey()
        keychain = nil
        super.tearDown()
    }

    func testInMemoryKeychainStoreSaveReadUpdateDelete() throws {
        let store = InMemoryKeychainStore()
        XCTAssertFalse(store.hasAPIKey())
        XCTAssertNil(try store.readAPIKey())

        try store.saveAPIKey("  AIzaTestKey12345  ")
        XCTAssertTrue(store.hasAPIKey())
        XCTAssertEqual(try store.readAPIKey(), "AIzaTestKey12345")

        try store.saveAPIKey("AIzaUpdatedKey999")
        XCTAssertEqual(try store.readAPIKey(), "AIzaUpdatedKey999")

        try store.deleteAPIKey()
        XCTAssertFalse(store.hasAPIKey())
        XCTAssertNil(try store.readAPIKey())
    }

    func testEmptyAPIKeyIsRejected() {
        let store = InMemoryKeychainStore()
        XCTAssertThrowsError(try store.saveAPIKey("   \n  ")) { error in
            XCTAssertEqual(error as? KeychainError, .emptyValue)
        }
    }

    func testRealKeychainLifecycleAndNeverWritesToUserDefaults() throws {
        let testKey = "AIzaTestSecretKey_\(UUID().uuidString)"
        do {
            try keychain.saveAPIKey(testKey)
        } catch KeychainError.unexpectedStatus(let status) where status == errSecMissingEntitlement {
            throw XCTSkip("Keychain entitlement unavailable in unsigned test runner (status \(status)).")
        }

        XCTAssertTrue(keychain.hasAPIKey())
        XCTAssertEqual(try keychain.readAPIKey(), testKey)

        // Verify the secret never leaks into UserDefaults.
        let defaultsDump = UserDefaults.standard.dictionaryRepresentation().values.map { "\($0)" }.joined(separator: " ")
        XCTAssertFalse(defaultsDump.contains(testKey), "API key must never be persisted in UserDefaults")

        // Update existing key
        let updatedKey = "AIzaUpdatedSecret_\(UUID().uuidString)"
        try keychain.saveAPIKey(updatedKey)
        XCTAssertEqual(try keychain.readAPIKey(), updatedKey)

        // Delete key
        try keychain.deleteAPIKey()
        XCTAssertFalse(keychain.hasAPIKey())
        XCTAssertNil(try keychain.readAPIKey())
    }
}
