import Foundation
import Observation
import MayCore

@Observable
final class GPSSimulator: @unchecked Sendable {
    var currentFix: GPSFix?
    var isRunning = false

    private var config = LocationConfig()
    private var jitterState: GPSJitterState?
    private var coldStart: GPSColdStartState?
    private var startTime: Date?
    private var timer: Timer?
    private var satellites: [SimulatedSatellite] = []

    func start(with config: LocationConfig) {
        self.config = config
        jitterState = GPSJitterState(centerLat: config.latitude, centerLon: config.longitude, radiusMeters: config.jitterRadius)
        satellites = generateSatelliteConstellation(count: Int.random(in: 8...12))
        if config.coldStart {
            coldStart = GPSColdStartState()
            startTime = Date()
        }
        isRunning = true
        scheduleTimer()
    }

    func updateConfig(_ config: LocationConfig) {
        self.config = config
        jitterState = GPSJitterState(centerLat: config.latitude, centerLon: config.longitude, radiusMeters: config.jitterRadius)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        currentFix = nil
    }

    private func scheduleTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / config.updateHz, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func tick() {
        guard var jitter = jitterState else { return }
        let pos = jitter.nextPosition()
        jitterState = jitter

        let elapsed = startTime.map { Date().timeIntervalSince($0) } ?? 20.0
        let accuracy: Double
        if let cs = coldStart, elapsed < 20 {
            accuracy = cs.accuracy(atSecond: elapsed)
        } else {
            accuracy = Double.random(in: config.accuracyMin...config.accuracyMax)
        }

        let hdop = accuracy / 6.0
        let vdop = hdop * 1.3

        currentFix = GPSFix(
            latitude: pos.lat,
            longitude: pos.lon,
            altitude: config.altitude + Double.random(in: -2...2),
            speed: 0,
            course: Double.random(in: 0...360),
            horizontalAccuracy: accuracy,
            verticalAccuracy: accuracy * 0.7,
            satellites: satellites,
            hdop: hdop,
            vdop: vdop,
            timestamp: Date()
        )
    }
}
