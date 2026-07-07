import Foundation
import SwiftUI
import Observation
import MayCore

@MainActor @Observable
final class AppState {
    var locationConfig = LocationConfig()
    var activeProfile = FingerprintProfile.random(name: "Default")
    var profiles: [FingerprintProfile] = []
    var injectedTargets: [InjectedTarget] = []
    var selectedTab: ControlTab = .location
    var isSimulating = false

    let gpsSimulator = GPSSimulator()
    let nmeaServer = NMEAServer()
    let coordinator = CoordinationServer()
    private var nmeaTimer: Timer?

    struct InjectedTarget: Identifiable, Sendable {
        let id = UUID()
        var pid: pid_t
        var name: String
        var method: InjectionMethod
        var connected: Bool
    }

    enum ControlTab: Sendable {
        case location, fingerprint
    }

    init() {
        profiles = [activeProfile]
    }

    func startSimulation() async {
        isSimulating = true
        gpsSimulator.start(with: locationConfig)
        nmeaServer.start()
        broadcastProfile()

        nmeaTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            if let fix = self.gpsSimulator.currentFix {
                self.nmeaServer.broadcast(fix: fix)
            }
        }
    }

    func stopSimulation() async {
        isSimulating = false
        nmeaTimer?.invalidate()
        nmeaTimer = nil
        gpsSimulator.stop()
        nmeaServer.stop()
        await coordinator.stop()
    }

    func updateLocation(lat: Double, lon: Double) {
        locationConfig.latitude = lat
        locationConfig.longitude = lon
        gpsSimulator.updateConfig(locationConfig)
        Task { await coordinator.broadcast(.updateLocation(locationConfig)) }
    }

    func broadcastProfile() {
        Task { await coordinator.broadcast(.updateFingerprint(activeProfile)) }
    }
}
