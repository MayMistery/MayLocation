import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) var state

    var body: some View {
        NavigationSplitView {
            ControlPanel()
                .navigationSplitViewColumnWidth(min: 320, ideal: 380, max: 450)
        } detail: {
            MapPanel()
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                SimulationToggle()
            }
        }
    }
}

struct ControlPanel: View {
    @Environment(AppState.self) var state

    var body: some View {
        @Bindable var s = state
        VStack(spacing: 0) {
            Picker("", selection: $s.selectedTab) {
                Label("Location", systemImage: "location.fill").tag(AppState.ControlTab.location)
                Label("Fingerprint", systemImage: "fingerprint").tag(AppState.ControlTab.fingerprint)
            }
            .pickerStyle(.segmented)
            .padding()

            Divider()

            switch state.selectedTab {
            case .location:
                LocationTab()
            case .fingerprint:
                FingerprintTab()
            }
        }
    }
}

struct SimulationToggle: View {
    @Environment(AppState.self) var state

    var body: some View {
        Button {
            Task {
                if state.isSimulating {
                    await state.stopSimulation()
                } else {
                    await state.startSimulation()
                }
            }
        } label: {
            Label(state.isSimulating ? "Stop" : "Start",
                  systemImage: state.isSimulating ? "stop.fill" : "play.fill")
        }
        .tint(state.isSimulating ? .red : .green)
    }
}
