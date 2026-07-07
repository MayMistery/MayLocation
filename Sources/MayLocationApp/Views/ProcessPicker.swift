import SwiftUI

struct ProcessPicker: View {
    @Environment(AppState.self) var state
    @State private var processManager = ProcessManager()
    @State private var showPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(state.injectedTargets) { target in
                HStack {
                    Circle().fill(target.connected ? .green : .orange).frame(width: 8, height: 8)
                    Text(target.name).font(.caption)
                    Spacer()
                    Text("PID \(target.pid)").font(.caption2).foregroundStyle(.secondary)
                }
            }

            HStack {
                Button("Launch App...") { showPicker = true }
                Button(action: { processManager.refresh() }) {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            ProcessPickerSheet(processManager: processManager) { app in
                if let url = app.bundleURL {
                    Task {
                        let result = try await InjectionEngine.launchWithDYLD(bundlePath: url.path)
                        if result.success {
                            state.injectedTargets.append(.init(
                                pid: result.pid, name: app.name, method: result.method, connected: true))
                        }
                    }
                }
                showPicker = false
            }
        }
        .onAppear { processManager.refresh() }
    }
}

struct ProcessPickerSheet: View {
    @Bindable var processManager: ProcessManager
    var onSelect: (ProcessManager.AppInfo) -> Void

    var body: some View {
        VStack {
            TextField("Filter...", text: $processManager.filter)
                .textFieldStyle(.roundedBorder)
                .padding()

            List(processManager.filtered) { app in
                Button {
                    onSelect(app)
                } label: {
                    HStack {
                        if let icon = app.icon {
                            Image(nsImage: icon).resizable().frame(width: 24, height: 24)
                        }
                        Text(app.name)
                        Spacer()
                        Text("PID \(app.id)").foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
            .frame(minHeight: 300)
        }
        .frame(width: 400)
        .padding()
    }
}
