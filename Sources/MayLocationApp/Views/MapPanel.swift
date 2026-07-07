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

            VStack(spacing: 8) {
                TextField("Search location...", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 250)
                    .onSubmit { searchLocation() }

                VerificationOverlay()
            }
            .padding()
        }
    }

    private func searchLocation() {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchText
        MKLocalSearch(request: request).start { response, _ in
            if let coord = response?.mapItems.first?.placemark.coordinate {
                state.updateLocation(lat: coord.latitude, lon: coord.longitude)
                position = .camera(MapCamera(centerCoordinate: coord, distance: 5000))
            }
        }
    }
}
