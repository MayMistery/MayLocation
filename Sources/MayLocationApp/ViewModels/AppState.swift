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
    }

    func stopSimulation() async {
        isSimulating = false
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
