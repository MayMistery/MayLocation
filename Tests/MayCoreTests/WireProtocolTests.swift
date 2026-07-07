import Testing
@testable import MayCore
import Foundation

@Test func encodeDecodeLocationMessage() throws {
    let config = LocationConfig(latitude: 31.2304, longitude: 121.4737, altitude: 5)
    let msg = MayMessage.updateLocation(config)
    let data = try WireCodec.encode(msg)

    let result = try WireCodec.decode(from: data)
    let (decoded, consumed) = try #require(result)
    #expect(consumed == data.count)
    if case .updateLocation(let c) = decoded {
        #expect(c.latitude == 31.2304)
        #expect(c.longitude == 121.4737)
    } else {
        Issue.record("Expected updateLocation message")
    }
}

@Test func encodeDecodeFingerprintMessage() throws {
    let profile = FingerprintProfile.random(name: "Test")
    let msg = MayMessage.updateFingerprint(profile)
    let data = try WireCodec.encode(msg)

    let result = try WireCodec.decode(from: data)
    let (decoded, _) = try #require(result)
    if case .updateFingerprint(let p) = decoded {
        #expect(p.name == "Test")
        #expect(p.hardwareUUID == profile.hardwareUUID)
    } else {
        Issue.record("Expected updateFingerprint message")
    }
}

@Test func partialDataReturnsNil() throws {
    let msg = MayMessage.ping
    let data = try WireCodec.encode(msg)
    let partial = Data(data.prefix(2))
    let result = try WireCodec.decode(from: partial)
    #expect(result == nil)
}

@Test func pingPongRoundtrip() throws {
    let ping = try WireCodec.encode(.ping)
    let (decoded, _) = try #require(try WireCodec.decode(from: ping))
    if case .ping = decoded {
        // good
    } else {
        Issue.record("Expected ping")
    }

    let pong = try WireCodec.encode(.pong)
    let (decoded2, _) = try #require(try WireCodec.decode(from: pong))
    if case .pong = decoded2 {
        // good
    } else {
        Issue.record("Expected pong")
    }
}
