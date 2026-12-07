import Testing
@testable import RemoteBuddy

@Suite("T1 and virtual Xiaomi HID mapping")
struct T1VirtualHIDMappingTests {
    @Test func rejectingVirtualXiaomiDoesNotRollBackPhysicalT1() {
        let defaults = EphemeralUserDefaults()
        var t1Mappings: [HIDUsageMapping] = []
        var xiaomiMappings: [HIDUsageMapping] = []
        var virtualWrites = 0
        let mapper = RemoteHIDKeyMapper(serviceProvider: {
            [
                RemoteHIDMappingService(registryID: 1, locationID: 10,
                    hasVirtualNamePrefix: false, family: .t1Remote,
                    readMappings: { t1Mappings }, setMappings: { t1Mappings = $0; return true }),
                RemoteHIDMappingService(registryID: 2, hasVirtualNamePrefix: true,
                    readMappings: { [] }, setMappings: { _ in virtualWrites += 1; return false }),
                RemoteHIDMappingService(registryID: 3, locationID: 30, hasVirtualNamePrefix: false,
                    readMappings: { xiaomiMappings }, setMappings: { xiaomiMappings = $0; return true }),
            ]
        }, recoveryDefaults: defaults, bootID: "test")

        #expect(mapper.apply(neutralizeVoiceKey: true))
        #expect(mapper.matchedServiceCount == 2)
        #expect(t1Mappings.contains(RemoteHIDKeyMappingPolicy.neutralT1VoiceSearchKey))
        #expect(xiaomiMappings.contains(RemoteHIDKeyMappingPolicy.neutralRemoteVoiceKey))
        #expect(virtualWrites == 0)
        mapper.pruneAppliedServices()
        #expect(mapper.refreshAppliedMappingsValidity(
            expectedPowerKeySuppression: false, expectedVoiceKeyNeutralization: true,
            requiresT1VoiceKeySuppression: true
        ))
        #expect(!mapper.needsReapply(suppressPowerKey: false, neutralizeVoiceKey: true))
        mapper.restore()
        #expect(t1Mappings.isEmpty)
        #expect(xiaomiMappings.isEmpty)
        #expect(virtualWrites == 0)
    }

    @Test(arguments: [false, true])
    func virtualXiaomiWithoutConfirmedPhysicalT1RemainsEligible(includeUnconfirmedT1: Bool) {
        let defaults = EphemeralUserDefaults()
        var mappings: [HIDUsageMapping] = []
        var t1Mappings: [HIDUsageMapping] = []
        let virtual = RemoteHIDMappingService(registryID: 1, hasVirtualNamePrefix: true,
            readMappings: { mappings }, setMappings: { mappings = $0; return true })
        let unconfirmedT1 = RemoteHIDMappingService(registryID: 2, family: .t1Remote,
            readMappings: { t1Mappings }, setMappings: { t1Mappings = $0; return true })
        let mapper = RemoteHIDKeyMapper(serviceProvider: {
            includeUnconfirmedT1 ? [virtual, unconfirmedT1] : [virtual]
        }, recoveryDefaults: defaults, bootID: "test")

        #expect(mapper.apply(neutralizeVoiceKey: true))
        #expect(mappings.contains(RemoteHIDKeyMappingPolicy.neutralRemoteVoiceKey))
        mapper.restore()
        #expect(mappings.isEmpty)
    }

    @Test func restoreStillFindsPreviouslyMappedVirtualXiaomiAfterT1Appears() {
        let defaults = EphemeralUserDefaults()
        var mappings: [HIDUsageMapping] = []
        let virtual = RemoteHIDMappingService(registryID: 1, hasVirtualNamePrefix: true,
            readMappings: { mappings }, setMappings: { mappings = $0; return true })
        let initialMapper = RemoteHIDKeyMapper(serviceProvider: { [virtual] },
            recoveryDefaults: defaults, bootID: "test")
        #expect(initialMapper.apply(neutralizeVoiceKey: true))

        let t1 = RemoteHIDMappingService(registryID: 2, locationID: 20,
            hasVirtualNamePrefix: false, family: .t1Remote,
            readMappings: { [] }, setMappings: { _ in false })
        let recoveryMapper = RemoteHIDKeyMapper(serviceProvider: { [virtual, t1] },
            recoveryDefaults: defaults, bootID: "test")
        recoveryMapper.restore()
        #expect(mappings.isEmpty)
    }
}
