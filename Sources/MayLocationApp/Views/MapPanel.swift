import SwiftUI
import MapKit
import CoreLocation
import MayCore

struct MapPanel: View {
    @Environment(AppState.self) var state
    @State private var position: MapCameraPosition = .camera(
        MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 1.2847, longitude: 103.8610), distance: 8000)
    )
    @State private var searchText = ""
    @State private var searchError = ""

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

            VStack(alignment: .trailing, spacing: 8) {
                HStack {
                    TextField("Search location...", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                        .onSubmit { performSearch() }
                    Button(action: performSearch) {
                        Image(systemName: "magnifyingglass")
                    }
                }
                if !searchError.isEmpty {
                    Text(searchError)
                        .font(.caption2)
                        .foregroundStyle(.red)
                }

                VerificationOverlay()
            }
            .padding()
        }
    }

    private func performSearch() {
        guard !searchText.isEmpty else { return }
        searchError = ""

        let geocoder = CLGeocoder()
        geocoder.geocodeAddressString(searchText) { placemarks, error in
            if let error {
                searchError = error.localizedDescription
                return
            }
            guard let location = placemarks?.first?.location?.coordinate else {
                searchError = "No results"
                return
            }
            state.updateLocation(lat: location.latitude, lon: location.longitude)
            position = .camera(MapCamera(centerCoordinate: location, distance: 5000))
            searchError = ""
        }
    }
}
