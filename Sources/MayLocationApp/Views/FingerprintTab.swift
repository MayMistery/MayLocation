import SwiftUI
import MayCore

struct FingerprintTab: View {
    @Environment(AppState.self) var state

    var body: some View {
        @Bindable var s = state
        Form {
            Section("Profile") {
                Picker("Active", selection: $s.activeProfile.id) {
                    ForEach(state.profiles) { p in
                        Text(p.name).tag(p.id)
                    }
                }
                HStack {
                    Button("Randomize All") {
                        state.activeProfile = .random(name: state.activeProfile.name)
                        state.broadcastProfile()
                    }
                    Button("New Profile") {
                        let p = FingerprintProfile.random()
                        state.profiles.append(p)
                        state.activeProfile = p
                    }
                }
            }

            Section("Hardware") {
                LabeledContent("UUID") { TextField("", text: $s.activeProfile.hardwareUUID).monospaced() }
                LabeledContent("Serial") { TextField("", text: $s.activeProfile.serialNumber).monospaced() }
                LabeledContent("Model") { TextField("", text: $s.activeProfile.model).monospaced() }
            }

            Section("Network") {
                LabeledContent("MAC") { TextField("", text: $s.activeProfile.macAddress).monospaced() }
                LabeledContent("Hostname") { TextField("", text: $s.activeProfile.hostname) }
            }

            Section("System") {
                LabeledContent("CPU") { TextField("", text: $s.activeProfile.cpuBrand) }
                LabeledContent("Cores") {
                    Stepper("\(state.activeProfile.cpuCores)", value: $s.activeProfile.cpuCores, in: 4...128)
                }
                LabeledContent("Memory") {
                    Stepper("\(state.activeProfile.memoryGB) GB", value: $s.activeProfile.memoryGB, in: 8...512, step: 8)
                }
                LabeledContent("OS Version") { TextField("", text: $s.activeProfile.osVersion) }
            }

            Section {
                Button("Apply to Targets") { state.broadcastProfile() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .formStyle(.grouped)
    }
}
