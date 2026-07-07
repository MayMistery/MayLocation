import Foundation
import Testing
@testable import MayCore

@Test func randomProfileHasValidUUID() {
    let profile = FingerprintProfile.random()
    #expect(profile.hardwareUUID.count == 36)
    #expect(profile.hardwareUUID.contains("-"))
}

@Test func randomProfileHasValidSerial() {
    let profile = FingerprintProfile.random()
    #expect(profile.serialNumber.count >= 10)
    #expect(profile.serialNumber.count <= 12)
    #expect(profile.serialNumber.allSatisfy { $0.isLetter || $0.isNumber })
}

@Test func randomProfileHasValidMAC() {
    let profile = FingerprintProfile.random()
    let parts = profile.macAddress.split(separator: ":")
    #expect(parts.count == 6)
    #expect(parts.allSatisfy { $0.count == 2 })
}

@Test func twoRandomProfilesAreDifferent() {
    let a = FingerprintProfile.random()
    let b = FingerprintProfile.random()
    #expect(a.hardwareUUID != b.hardwareUUID)
    #expect(a.serialNumber != b.serialNumber)
}

@Test func profileEncodesAndDecodes() throws {
    let profile = FingerprintProfile.random()
    let data = try JSONEncoder().encode(profile)
    let decoded = try JSONDecoder().decode(FingerprintProfile.self, from: data)
    #expect(decoded.hardwareUUID == profile.hardwareUUID)
    #expect(decoded.hostname == profile.hostname)
}
