import SwiftUI

struct VerificationOverlay: View {
    @Environment(AppState.self) var state

    var body: some View {
        if state.isSimulating {
            VStack(alignment: .leading, spacing: 4) {
                Label("Simulating", systemImage: "antenna.radiowaves.left.and.right")
                    .font(.caption.bold())
                    .foregroundStyle(.green)

                if let fix = state.gpsSimulator.currentFix {
                    Text("\(fix.latitude, specifier: "%.6f"), \(fix.longitude, specifier: "%.6f")")
                        .font(.caption2.monospaced())
                    Text("±\(fix.horizontalAccuracy, specifier: "%.1f")m | \(fix.satellites.count) sats")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Divider()

                Text("Targets: \(state.injectedTargets.count)")
                    .font(.caption2)
                Text("NMEA clients: \(state.nmeaServer.clientCount)")
                    .font(.caption2)
            }
            .padding(10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}
