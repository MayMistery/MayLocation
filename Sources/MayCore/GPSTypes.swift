import Foundation

public struct SimulatedSatellite: Codable, Sendable {
    public var prn: Int
    public var elevation: Double
    public var azimuth: Double
    public var snr: Int

    public init(prn: Int, elevation: Double, azimuth: Double, snr: Int) {
        self.prn = prn
        self.elevation = elevation
        self.azimuth = azimuth
        self.snr = snr
    }
}

public struct GPSFix: Sendable {
    public var latitude: Double
    public var longitude: Double
    public var altitude: Double
    public var speed: Double
    public var course: Double
    public var horizontalAccuracy: Double
    public var verticalAccuracy: Double
    public var satellites: [SimulatedSatellite]
    public var hdop: Double
    public var vdop: Double
    public var timestamp: Date

    public init(latitude: Double, longitude: Double, altitude: Double,
                speed: Double = 0, course: Double = 0,
                horizontalAccuracy: Double = 10, verticalAccuracy: Double = 5,
                satellites: [SimulatedSatellite] = [], hdop: Double = 1.0,
                vdop: Double = 1.5, timestamp: Date = Date()) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.speed = speed
        self.course = course
        self.horizontalAccuracy = horizontalAccuracy
        self.verticalAccuracy = verticalAccuracy
        self.satellites = satellites
        self.hdop = hdop
        self.vdop = vdop
        self.timestamp = timestamp
    }
}
