import Foundation

public enum MayMessage: Codable, Sendable {
    case updateLocation(LocationConfig)
    case updateFingerprint(FingerprintProfile)
    case ping
    case pong
    case status(HookStatus)
}

public struct LocationConfig: Codable, Sendable, Equatable {
    public var latitude: Double
    public var longitude: Double
    public var altitude: Double
    public var jitterRadius: Double
    public var accuracyMin: Double
    public var accuracyMax: Double
    public var updateHz: Double
    public var coldStart: Bool

    public init(latitude: Double = 35.6762, longitude: Double = 139.6503,
                altitude: Double = 40, jitterRadius: Double = 5,
                accuracyMin: Double = 5, accuracyMax: Double = 15,
                updateHz: Double = 1.0, coldStart: Bool = false) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.jitterRadius = jitterRadius
        self.accuracyMin = accuracyMin
        self.accuracyMax = accuracyMax
        self.updateHz = updateHz
        self.coldStart = coldStart
    }
}

public struct HookStatus: Codable, Sendable {
    public var locationHooked: Bool
    public var iokitHooked: Bool
    public var networkHooked: Bool
    public var sysctlHooked: Bool
    public var filesystemHooked: Bool
    public var rendererHooked: Bool

    public init(locationHooked: Bool = false, iokitHooked: Bool = false,
                networkHooked: Bool = false, sysctlHooked: Bool = false,
                filesystemHooked: Bool = false, rendererHooked: Bool = false) {
        self.locationHooked = locationHooked
        self.iokitHooked = iokitHooked
        self.networkHooked = networkHooked
        self.sysctlHooked = sysctlHooked
        self.filesystemHooked = filesystemHooked
        self.rendererHooked = rendererHooked
    }
}

public enum WireCodec {
    public static func encode(_ msg: MayMessage) throws -> Data {
        let data = try JSONEncoder().encode(msg)
        var length = UInt32(data.count).bigEndian
        return Data(bytes: &length, count: 4) + data
    }

    public static func decode(from data: Data) throws -> (MayMessage, Int)? {
        guard data.count >= 4 else { return nil }
        let length = data.prefix(4).withUnsafeBytes { $0.load(as: UInt32.self).bigEndian }
        let total = 4 + Int(length)
        guard data.count >= total else { return nil }
        let payload = data[4..<total]
        let msg = try JSONDecoder().decode(MayMessage.self, from: Data(payload))
        return (msg, total)
    }
}
