import SwiftUI
import MapKit
import CoreLocation
import MayCore

struct MapPanel: View {
    @Environment(AppState.self) var state
    @State private var position: MapCameraPosition = .automatic
    @State private var searchText = ""

    var body: some View {
        ZStack(alignment: .topTrailing) {
            MapReader { proxy in
                Map(position: $position, interactionModes: .all) {
                    if state.isSimulating, let fix = state.gpsSimulator.currentFix {
                        Annotation("Simulated", coordinate: CLLocationCoordinate2D(
                            latitude: fix.latitude, longitude: fix.longitude)) {
                            ZStack {
                                Circle()
                                    .fill(.blue.opacity(0.15))
                                    .frame(width: 40, height: 40)
                                Circle()
                                    .fill(.blue)
                                    .frame(width: 12, height: 12)
                            }
                        }
                    }
                    Annotation("Target", coordinate: CLLocationCoordinate2D(
                        latitude: state.locationConfig.latitude,
                        longitude: state.locationConfig.longitude)) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.title)
                            .foregroundStyle(.red)
                    }
                }
                .mapStyle(.standard(elevation: .realistic))
                .onTapGesture { screenPoint in
                    if let coord = proxy.convert(screenPoint, from: .local) {
                        state.updateLocation(lat: coord.latitude, lon: coord.longitude)
                    }
                }
            }

            VStack(spacing: 8) {
                HStack {
                    TextField("Search location...", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                        .onSubmit { searchLocation() }
                    Button(action: searchLocation) {
                        Image(systemName: "magnifyingglass")
                    }
                }

                VerificationOverlay()
            }
            .padding()
        }
    }

    private func searchLocation() {
        guard !searchText.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchText
        Task {
            let search = MKLocalSearch(request: request)
            if let response = try? await search.start(),
               let coord = response.mapItems.first?.placemark.coordinate {
                state.updateLocation(lat: coord.latitude, lon: coord.longitude)
                position = .camera(MapCamera(centerCoordinate: coord, distance: 5000))
            }
        }
    }
}
