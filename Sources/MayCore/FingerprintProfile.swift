import Foundation

public struct FingerprintProfile: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    public var name: String
    public var hardwareUUID: String
    public var serialNumber: String
    public var model: String
    public var hostname: String
    public var macAddress: String
    public var cpuBrand: String
    public var cpuCores: Int
    public var memoryGB: Int
    public var osVersion: String
    public var diskUUID: String
    public var canvasSeed: UInt32
    public var audioSeed: UInt32
    public var enabledLayers: EnabledLayers

    public struct EnabledLayers: Codable, Sendable, OptionSet {
        public var rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let iokit = EnabledLayers(rawValue: 1 << 0)
        public static let network = EnabledLayers(rawValue: 1 << 1)
        public static let sysctl = EnabledLayers(rawValue: 1 << 2)
        public static let filesystem = EnabledLayers(rawValue: 1 << 3)
        public static let renderer = EnabledLayers(rawValue: 1 << 4)
        public static let all: EnabledLayers = [.iokit, .network, .sysctl, .filesystem, .renderer]
    }

    public init(id: UUID = UUID(), name: String = "Untitled",
                hardwareUUID: String, serialNumber: String, model: String,
                hostname: String, macAddress: String, cpuBrand: String,
                cpuCores: Int, memoryGB: Int, osVersion: String,
                diskUUID: String, canvasSeed: UInt32, audioSeed: UInt32,
                enabledLayers: EnabledLayers = .all) {
        self.id = id
        self.name = name
        self.hardwareUUID = hardwareUUID
        self.serialNumber = serialNumber
        self.model = model
        self.hostname = hostname
        self.macAddress = macAddress
        self.cpuBrand = cpuBrand
        self.cpuCores = cpuCores
        self.memoryGB = memoryGB
        self.osVersion = osVersion
        self.diskUUID = diskUUID
        self.canvasSeed = canvasSeed
        self.audioSeed = audioSeed
        self.enabledLayers = enabledLayers
    }

    public static func random(name: String? = nil) -> FingerprintProfile {
        let models = ["Mac15,3", "Mac15,6", "Mac15,8", "Mac16,1", "Mac16,5", "Mac14,7", "Mac14,12"]
        let cpus = ["Apple M3", "Apple M3 Pro", "Apple M3 Max", "Apple M4", "Apple M4 Pro", "Apple M2 Ultra"]
        let memories = [8, 16, 18, 24, 32, 36, 48, 64, 96, 128]
        let hostPrefixes = ["MacBook-Pro", "MacBook-Air", "Mac-Studio", "iMac", "Mac-mini", "Mac-Pro"]
        let hostSuffixes = ["de", "Work", "Home", "Dev", "2", "Pro"]

        return FingerprintProfile(
            name: name ?? "Profile-\(Int.random(in: 1000...9999))",
            hardwareUUID: UUID().uuidString,
            serialNumber: generateSerial(),
            model: models.randomElement()!,
            hostname: "\(hostPrefixes.randomElement()!)-\(hostSuffixes.randomElement()!)",
            macAddress: generateMAC(),
            cpuBrand: cpus.randomElement()!,
            cpuCores: [8, 10, 12, 14, 16, 20, 24].randomElement()!,
            memoryGB: memories.randomElement()!,
            osVersion: "26.\(Int.random(in: 0...4)).\(Int.random(in: 0...3))",
            diskUUID: UUID().uuidString,
            canvasSeed: UInt32.random(in: 0...UInt32.max),
            audioSeed: UInt32.random(in: 0...UInt32.max)
        )
    }

    private static func generateSerial() -> String {
        let chars = "ABCDEFGHJKLMNPQRSTUVWXYZ0123456789"
        let length = Int.random(in: 10...12)
        return String((0..<length).map { _ in chars.randomElement()! })
    }

    private static func generateMAC() -> String {
        let ouis = ["a4:83:e7", "3c:22:fb", "f0:18:98", "dc:a9:04", "88:66:5a", "ac:de:48"]
        let oui = ouis.randomElement()!
        let suffix = (0..<3).map { _ in String(format: "%02x", Int.random(in: 0...255)) }.joined(separator: ":")
        return "\(oui):\(suffix)"
    }
}
