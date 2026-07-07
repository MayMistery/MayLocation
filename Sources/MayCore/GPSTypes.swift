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

public struct GPSJitterState: Sendable {
    public var centerLat: Double
    public var centerLon: Double
    public var radiusMeters: Double
    private var currentOffsetLat: Double = 0
    private var currentOffsetLon: Double = 0

    public init(centerLat: Double, centerLon: Double, radiusMeters: Double) {
        self.centerLat = centerLat
        self.centerLon = centerLon
        self.radiusMeters = radiusMeters
    }

    public mutating func nextPosition() -> (lat: Double, lon: Double) {
        let stepMeters = radiusMeters * 0.15
        let metersPerDegreeLat = 111_320.0
        let metersPerDegreeLon = 111_320.0 * cos(centerLat * .pi / 180)

        currentOffsetLat += gaussianRandom() * stepMeters / metersPerDegreeLat
        currentOffsetLon += gaussianRandom() * stepMeters / metersPerDegreeLon

        let dist = sqrt(currentOffsetLat * currentOffsetLat * metersPerDegreeLat * metersPerDegreeLat +
                       currentOffsetLon * currentOffsetLon * metersPerDegreeLon * metersPerDegreeLon)
        if dist > radiusMeters {
            let scale = radiusMeters * 0.8 / dist
            currentOffsetLat *= scale
            currentOffsetLon *= scale
        }
        return (centerLat + currentOffsetLat, centerLon + currentOffsetLon)
    }

    private func gaussianRandom() -> Double {
        let u1 = Double.random(in: 0.001...1.0)
        let u2 = Double.random(in: 0...1.0)
        return sqrt(-2.0 * log(u1)) * cos(2.0 * .pi * u2)
    }
}

public struct GPSColdStartState: Sendable {
    public init() {}

    public func accuracy(atSecond t: Double) -> Double {
        if t < 5 { return 100 - t * 10 }
        if t < 15 { return 50 * exp(-0.15 * (t - 5)) }
        return Double.random(in: 5...15)
    }
}

public func generateSatelliteConstellation(count: Int) -> [SimulatedSatellite] {
    (0..<count).map { i in
        SimulatedSatellite(
            prn: Int.random(in: 1...32),
            elevation: Double.random(in: 10...85),
            azimuth: Double(i) * (360.0 / Double(count)) + Double.random(in: -15...15),
            snr: Int.random(in: 25...50)
        )
    }
}
