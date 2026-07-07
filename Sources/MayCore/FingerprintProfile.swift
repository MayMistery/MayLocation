import Foundation

public struct FingerprintProfile: Codable, Sendable, Identifiable {
    public var id: UUID = UUID()
    public var name: String = "Stub"
    // Full implementation comes in Task 2
}
