import SwiftUI
import MayCore

struct LocationTab: View {
    @Environment(AppState.self) var state

    var body: some View {
        @Bindable var s = state
        Form {
            Section("Target") {
                ProcessPicker()
            }

            Section("Coordinates") {
                LabeledContent("Latitude") {
                    TextField("", value: $s.locationConfig.latitude, format: .number)
                        .frame(width: 140)
                }
                LabeledContent("Longitude") {
                    TextField("", value: $s.locationConfig.longitude, format: .number)
                        .frame(width: 140)
                }
                LabeledContent("Altitude (m)") {
                    TextField("", value: $s.locationConfig.altitude, format: .number)
                        .frame(width: 100)
                }
            }

            Section("GPS Realism") {
                LabeledContent("Jitter Radius") {
                    HStack {
                        Slider(value: $s.locationConfig.jitterRadius, in: 1...20, step: 1)
                        Text("\(Int(state.locationConfig.jitterRadius))m")
                            .monospacedDigit().frame(width: 30)
                    }
                }
                LabeledContent("Update Rate") {
                    HStack {
                        Slider(value: $s.locationConfig.updateHz, in: 0.5...5, step: 0.5)
                        Text("\(state.locationConfig.updateHz, specifier: "%.1f") Hz")
                            .monospacedDigit().frame(width: 50)
                    }
                }
                LabeledContent("Accuracy") {
                    HStack {
                        TextField("Min", value: $s.locationConfig.accuracyMin, format: .number)
                            .frame(width: 50)
                        Text("–")
                        TextField("Max", value: $s.locationConfig.accuracyMax, format: .number)
                            .frame(width: 50)
                        Text("m")
                    }
                }
                Toggle(isOn: $s.locationConfig.coldStart) {
                    VStack(alignment: .leading) {
                        Text("Simulate GPS Warm-up")
                        Text("Starts with low accuracy, improves over ~15s (like real GPS)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("NMEA Server") {
                LabeledContent("Port") { Text("4352").monospaced() }
                LabeledContent("Clients") { Text("\(state.nmeaServer.clientCount)") }
                LabeledContent("Status") {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(state.nmeaServer.isRunning ? .green : .gray)
                            .frame(width: 8, height: 8)
                        Text(state.nmeaServer.isRunning ? "Running" : "Stopped")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: state.locationConfig) {
            if state.isSimulating {
                state.gpsSimulator.updateConfig(state.locationConfig)
                Task { await state.coordinator.broadcast(.updateLocation(state.locationConfig)) }
            }
        }
    }
}
