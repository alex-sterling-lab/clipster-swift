import XCTest
import Security
@testable import Clipster

final class KeychainTests: XCTestCase {
    func testExpoQueryUsesBinaryAccountAndGenericAttributes() {
        for key in ["automontage.token", "device_id"] {
            let query = KeychainStore.query(key)
            XCTAssertEqual(query[kSecAttrService as String] as? String, "app:no-auth")
            XCTAssertEqual(query[kSecAttrAccount as String] as? Data, Data(key.utf8))
            XCTAssertEqual(query[kSecAttrGeneric as String] as? Data, Data(key.utf8))
            XCTAssertEqual(query[kSecClass as String] as? String, kSecClassGenericPassword as String)
        }
    }
    func testCredentialsReadExistingExpoNamesAndKeepDeviceAcrossInstances() async throws {
        let store = InMemoryKeychain(["automontage.token": "OLD-TEST", "device_id": "existing-device-123"])
        let credentials = CredentialStore(store: store)
        let token = try await credentials.token()
        let device = try await credentials.deviceID()
        let second = try await CredentialStore(store: store).deviceID()
        XCTAssertEqual(token, "OLD-TEST")
        XCTAssertEqual(device, "existing-device-123")
        XCTAssertEqual(second, device)
    }
    func testNewDeviceIsPersisted() async throws {
        let store = InMemoryKeychain()
        let credentials = CredentialStore(store: store)
        let first = try await credentials.deviceID()
        let second = try await credentials.deviceID()
        XCTAssertNotNil(UUID(uuidString: first))
        XCTAssertEqual(first, second)
        let stored = try await store.read("device_id")
        XCTAssertEqual(stored, first)
    }
    func testConcurrentDeviceRequestsKeepOneIdentity() async throws {
        let credentials = CredentialStore(store: InMemoryKeychain())
        async let first = credentials.deviceID()
        async let second = credentials.deviceID()
        let (one, two) = try await (first, second)
        XCTAssertEqual(one, two)
    }
    func testLateTrialResponseCannotOverwriteActivatedKey() async throws {
        let store = InMemoryKeychain()
        let transport = TrialGateTransport()
        let client = ClipsterAPIClient(credentials: CredentialStore(store: store), transport: transport)
        let trial = Task { try await client.ensureKey() }
        await transport.waitForTrial()
        _ = try await client.verifyKey("abcd1234")
        await transport.releaseTrial()
        try await trial.value
        let saved = try await store.read("automontage.token")
        XCTAssertEqual(saved, "ABCD-1234")
    }
    func testKeychainReadFailureDoesNotReplaceDevice() async throws {
        let store = InMemoryKeychain(["device_id": "existing-device-123"])
        await store.setUnreadable(true)
        do { _ = try await CredentialStore(store: store).deviceID(); XCTFail("Expected Keychain failure") }
        catch { XCTAssertTrue(error is KeychainFailure) }
        await store.setUnreadable(false)
        let stored = try await store.read("device_id")
        XCTAssertEqual(stored, "existing-device-123")
    }
    func testFailedVerificationPreservesOldKeyAndSuccessReplacesIt() async throws {
        let store = InMemoryKeychain(["automontage.token": "OLD-TEST"])
        let transport = StubTransport([.init(data: Data(#"{"code":"AUTH_REQUIRED"}"#.utf8), status: 401), .init(data: Fixtures.quota, status: 200)])
        let client = ClipsterAPIClient(credentials: CredentialStore(store: store), transport: transport)
        do { _ = try await client.verifyKey("bad"); XCTFail("Expected auth failure") }
        catch { XCTAssertEqual((error as? APIError)?.code, "AUTH_REQUIRED") }
        let preserved = try await store.read("automontage.token")
        XCTAssertEqual(preserved, "OLD-TEST")
        _ = try await client.verifyKey(" abcd 1234 ")
        let replaced = try await store.read("automontage.token")
        XCTAssertEqual(replaced, "ABCD-1234")
    }
    func testNormalizationPreservesLongKeys() {
        XCTAssertEqual(CredentialStore.normalize(" abcd-1234 "), "ABCD-1234")
        XCTAssertEqual(CredentialStore.normalize(" long-test-value "), "long-test-value")
    }
}
