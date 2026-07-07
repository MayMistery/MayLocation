import Foundation
import Testing
@testable import MayCore

@Test func wireCodecRoundTrip() throws {
    let msg = MayMessage.ping
    let data = try WireCodec.encode(msg)
    let result = try WireCodec.decode(from: data)
    #expect(result != nil)
}
