import SwiftUI
import MapKit
import CoreLocation
import MayCore
import AppKit

struct MapPanel: View {
    @Environment(AppState.self) var state
    @State private var position: MapCameraPosition = .camera(
        MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 1.2847, longitude: 103.8610), distance: 8000)
    )
    @State private var searchVM = SearchViewModel()

    var body: some View {
        ZStack(alignment: .topTrailing) {
            MapReader { proxy in
                Map(position: $position, interactionModes: [.pan, .zoom, .rotate, .pitch]) {
                    if state.isSimulating, let fix = state.gpsSimulator.currentFix {
                        Annotation("", coordinate: CLLocationCoordinate2D(
                            latitude: fix.latitude, longitude: fix.longitude)) {
                            ZStack {
                                Circle()
                                    .fill(.blue.opacity(0.12))
                                    .frame(width: 44, height: 44)
                                Circle()
                                    .fill(.blue)
                                    .frame(width: 12, height: 12)
                                    .shadow(color: .blue.opacity(0.5), radius: 4)
                            }
                        }
                    }
                    Annotation("", coordinate: CLLocationCoordinate2D(
                        latitude: state.locationConfig.latitude,
                        longitude: state.locationConfig.longitude)) {
                        VStack(spacing: 0) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(.red)
                                .shadow(radius: 2)
                            Image(systemName: "arrowtriangle.down.fill")
                                .font(.system(size: 8))
                                .foregroundStyle(.red)
                                .offset(y: -4)
                        }
                    }
                }
                .mapStyle(.standard(elevation: .realistic))
                .simultaneousGesture(
                    SpatialTapGesture()
                        .onEnded { value in
                            if let coord = proxy.convert(value.location, from: .local) {
                                state.updateLocation(lat: coord.latitude, lon: coord.longitude)
                            }
                        }
                )
            }

            VStack(alignment: .trailing, spacing: 0) {
                SearchBar(viewModel: $searchVM, onSelect: { coord in
                    state.updateLocation(lat: coord.latitude, lon: coord.longitude)
                    position = .camera(MapCamera(centerCoordinate: coord, distance: 3000))
                })
                .frame(width: 300)

                Spacer()

                VerificationOverlay()
            }
            .padding()
        }
    }
}

// MARK: - Search

@MainActor @Observable
final class SearchViewModel {
    var query = ""
    var results: [SearchResult] = []
    var isSearching = false
    var showResults = false

    private var completer: MKLocalSearchCompleter?
    private var completerDelegate: CompleterDelegate?

    struct SearchResult: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let coordinate: CLLocationCoordinate2D?
        let completion: MKLocalSearchCompletion?
    }

    func startCompleter() {
        let delegate = CompleterDelegate { [weak self] completions in
            self?.handleCompletions(completions)
        }
        let c = MKLocalSearchCompleter()
        c.resultTypes = [.address, .pointOfInterest, .query]
        c.delegate = delegate
        completer = c
        completerDelegate = delegate
    }

    func updateQuery(_ text: String) {
        query = text
        if text.isEmpty {
            results = []
            showResults = false
            return
        }

        if let coord = parseCoordinate(text) {
            results = [SearchResult(title: "📍 \(String(format: "%.5f, %.5f", coord.latitude, coord.longitude))",
                                    subtitle: "Go to coordinates", coordinate: coord, completion: nil)]
            showResults = true
            return
        }

        showResults = true
        completer?.queryFragment = text
    }

    func select(_ result: SearchResult) async -> CLLocationCoordinate2D? {
        showResults = false
        if let coord = result.coordinate { return coord }
        guard let completion = result.completion else { return nil }

        let request = MKLocalSearch.Request(completion: completion)
        do {
            let response = try await MKLocalSearch(request: request).start()
            return response.mapItems.first?.placemark.coordinate
        } catch {
            return nil
        }
    }

    func searchDirect() async -> CLLocationCoordinate2D? {
        guard !query.isEmpty else { return nil }
        showResults = false
        isSearching = true
        defer { isSearching = false }

        if let coord = parseCoordinate(query) { return coord }

        let geocoder = CLGeocoder()
        if let placemarks = try? await geocoder.geocodeAddressString(query),
           let loc = placemarks.first?.location?.coordinate {
            return loc
        }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let response = try? await MKLocalSearch(request: request).start(),
           let item = response.mapItems.first {
            return item.placemark.coordinate
        }
        return nil
    }

    private func parseCoordinate(_ text: String) -> CLLocationCoordinate2D? {
        let cleaned = text.trimmingCharacters(in: .whitespaces)
        let separators: [String] = [",", " ", ";"]
        for sep in separators {
            let parts = cleaned.split(separator: Character(sep)).map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2, let lat = Double(parts[0]), let lon = Double(parts[1]),
               lat >= -90, lat <= 90, lon >= -180, lon <= 180 {
                return CLLocationCoordinate2D(latitude: lat, longitude: lon)
            }
        }
        return nil
    }

    private func handleCompletions(_ completions: [MKLocalSearchCompletion]) {
        results = completions.prefix(6).map { c in
            SearchResult(title: c.title, subtitle: c.subtitle, coordinate: nil, completion: c)
        }
    }
}

private class CompleterDelegate: NSObject, MKLocalSearchCompleterDelegate {
    let onResults: ([MKLocalSearchCompletion]) -> Void
    init(onResults: @escaping ([MKLocalSearchCompletion]) -> Void) { self.onResults = onResults }
    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) { onResults(completer.results) }
    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {}
}

struct SearchBar: View {
    @Binding var viewModel: SearchViewModel
    var onSelect: (CLLocationCoordinate2D) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search or enter coordinates...", text: $viewModel.query)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        Task {
                            if let coord = await viewModel.searchDirect() {
                                onSelect(coord)
                            }
                        }
                    }
                    .onChange(of: viewModel.query) { _, newValue in
                        viewModel.updateQuery(newValue)
                    }

                if viewModel.isSearching {
                    ProgressView()
                        .scaleEffect(0.6)
                        .frame(width: 16, height: 16)
                }

                if !viewModel.query.isEmpty {
                    Button(action: {
                        viewModel.query = ""
                        viewModel.results = []
                        viewModel.showResults = false
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))

            if viewModel.showResults && !viewModel.results.isEmpty {
                VStack(spacing: 0) {
                    ForEach(viewModel.results) { result in
                        Button {
                            Task {
                                if let coord = await viewModel.select(result) {
                                    onSelect(coord)
                                    viewModel.query = result.title
                                }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.title)
                                    .font(.callout)
                                    .lineLimit(1)
                                if !result.subtitle.isEmpty {
                                    Text(result.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if result.id != viewModel.results.last?.id {
                            Divider().padding(.leading, 10)
                        }
                    }
                }
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .padding(.top, 4)
            }
        }
        .onAppear { viewModel.startCompleter() }
    }
}
