import Testing
import HeadroomCore

@Test func packageLoads() {
    #expect(!HeadroomCoreVersion.current.isEmpty)
    #expect(QuotaKeychainStore.serviceName == "com.alcolife.headroom.agent-quota")
}
