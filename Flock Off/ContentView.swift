// PRD: App Shell
// Purpose: Provide the primary navigation structure as a bottom tab bar with five tabs: Map, Meetings, Take Action, Forum, Profile.
// Scope: Lightweight router that hosts feature entry screens. Each screen is a placeholder to be implemented in its module.
// Notes: Accessibility labels added. Safety disclaimer surfaced in Profile for now.

import SwiftUI
import MapKit
import CoreLocation
import Combine

struct ContentView: View {
    var body: some View {
        TabView {
            MapScreen()
                .tabItem {
                    Label("Map", systemImage: "map")
                }
                .accessibilityLabel("Map")

            MeetingsScreen()
                .tabItem {
                    Label("Meetings", systemImage: "calendar")
                }
                .accessibilityLabel("Meetings")

            ActionBoardScreen()
                .tabItem {
                    Label("Take Action", systemImage: "person.3")
                }
                .accessibilityLabel("Take Action")

            OptOutFormView()
                .tabItem {
                    Label("Opt-Out", systemImage: "doc.richtext")
                }
                .accessibilityLabel("Opt-Out")

            ForumHomeModuleView()
                .tabItem {
                    Label("Forum", systemImage: "text.bubble")
                }
                .accessibilityLabel("Forum")

            ProfileScreen()
                .tabItem {
                    Label("Profile", systemImage: "person.crop.circle")
                }
                .accessibilityLabel("Profile")
        }
    }
}

// Placeholder feature entry screens (will be replaced by modules under Features/)

// MARK: - Camera Locations Model & Persistence

struct CameraLocation: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var latitude: Double
    var longitude: Double

    init(id: UUID = UUID(), title: String = "Flock Camera", latitude: Double, longitude: Double) {
        self.id = id
        self.title = title
        self.latitude = latitude
        self.longitude = longitude
    }

    var coordinate: CLLocationCoordinate2D {
        get { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
        set { latitude = newValue.latitude; longitude = newValue.longitude }
    }
}

final class CameraDatabase: ObservableObject {
    @Published var items: [CameraLocation] = [] {
        didSet { save() }
    }

    private let fileURL: URL

    init(filename: String = "cameras.json") {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.fileURL = docs.appendingPathComponent(filename)
        load()
    }

    func add(at coordinate: CLLocationCoordinate2D) {
        let item = CameraLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        items.append(item)
    }

    func update(id: UUID, to coordinate: CLLocationCoordinate2D) {
        if let idx = items.firstIndex(where: { $0.id == id }) {
            items[idx].coordinate = coordinate
        }
    }

    private func load() {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            do {
                let data = try Data(contentsOf: fileURL)
                let decoded = try JSONDecoder().decode([CameraLocation].self, from: data)
                self.items = decoded
            } catch {
                print("CameraDatabase load error:", error)
            }
        } else {
            // Optional seed from bundled CSV; do not fail if missing
            seedFromCSVIfAvailable()
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: fileURL)
        } catch {
            print("CameraDatabase save error:", error)
        }
    }

    private func seedFromCSVIfAvailable() {
        guard let url = Bundle.main.url(forResource: "default", withExtension: "csv") else {
            print("CameraDatabase: default.csv not found in bundle (seeding skipped)")
            return
        }
        do {
            let data = try Data(contentsOf: url)
            guard let text = String(data: data, encoding: .utf8) else { return }
            var seeded: [CameraLocation] = []
            let lines = text.split(whereSeparator: { $0.isNewline })
            for line in lines {
                // Expect CSV columns: latitude,longitude,title (title optional)
                let parts = line.split(separator: ",", omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                guard parts.count >= 2 else { continue }
                guard let lat = Double(parts[0]), let lon = Double(parts[1]) else { continue }
                let title = parts.count >= 3 && !parts[2].isEmpty ? parts[2] : "Flock Camera"
                let item = CameraLocation(title: title, latitude: lat, longitude: lon)
                seeded.append(item)
            }
            if !seeded.isEmpty {
                DispatchQueue.main.async {
                    self.items = seeded
                }
            }
        } catch {
            print("CameraDatabase CSV seed error:", error)
        }
    }
}

// MARK: - Location Manager

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var userLocation: CLLocation? = nil

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        userLocation = locations.last
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("CLLocationManager error:", error)
    }
}

// MARK: - MKMapView wrapper with draggable annotations

final class CameraAnnotation: NSObject, MKAnnotation {
    let id: UUID
    dynamic var coordinate: CLLocationCoordinate2D
    var title: String?

    init(id: UUID, title: String?, coordinate: CLLocationCoordinate2D) {
        self.id = id
        self.coordinate = coordinate
        self.title = title
        super.init()
    }
}

struct MapViewRepresentable: UIViewRepresentable {
    @Binding var cameraLocations: [CameraLocation]
    @Binding var centerCoordinate: CLLocationCoordinate2D
    @Binding var programmaticCenter: CLLocationCoordinate2D?
    var showsUserLocation: Bool = true
    var onDragEnd: (UUID, CLLocationCoordinate2D) -> Void

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.showsUserLocation = showsUserLocation
        map.userTrackingMode = .follow
        map.pointOfInterestFilter = .includingAll
        return map
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        // Handle programmatic centering requests
        if let target = programmaticCenter {
            var span = uiView.region.span
            if span.latitudeDelta == 0 || span.longitudeDelta == 0 {
                span = MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            }
            let region = MKCoordinateRegion(center: target, span: span)
            uiView.setRegion(region, animated: true)
            DispatchQueue.main.async {
                self.programmaticCenter = nil
            }
        }

        // Sync annotations
        let existing = uiView.annotations.compactMap { $0 as? CameraAnnotation }
        let existingIds = Set(existing.map { $0.id })
        let desiredIds = Set(cameraLocations.map { $0.id })

        // Remove annotations that no longer exist
        let toRemove = existing.filter { !desiredIds.contains($0.id) }
        uiView.removeAnnotations(toRemove)

        // Add missing annotations
        let toAdd = cameraLocations.filter { !existingIds.contains($0.id) }
        for loc in toAdd {
            let ann = CameraAnnotation(id: loc.id, title: loc.title, coordinate: loc.coordinate)
            uiView.addAnnotation(ann)
        }

        // Update coordinates for existing annotations
        for loc in cameraLocations {
            if let ann = existing.first(where: { $0.id == loc.id }) {
                if ann.coordinate.latitude != loc.latitude || ann.coordinate.longitude != loc.longitude {
                    ann.coordinate = loc.coordinate
                }
            }
        }

        // Keep a soft tie between map center and binding (no animation here)
        let mapCenter = uiView.region.center
        if mapCenter.latitude != centerCoordinate.latitude || mapCenter.longitude != centerCoordinate.longitude {
            // Update binding when user pans
            DispatchQueue.main.async {
                self.centerCoordinate = mapCenter
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, MKMapViewDelegate {
        let parent: MapViewRepresentable
        init(_ parent: MapViewRepresentable) { self.parent = parent }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation { return nil }
            let id = "cameraMarker"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.canShowCallout = true
            view.isDraggable = true
            view.glyphImage = UIImage(systemName: "camera.viewfinder")
            view.markerTintColor = .systemYellow
            return view
        }

        func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView, didChange newState: MKAnnotationView.DragState, fromOldState oldState: MKAnnotationView.DragState) {
            guard let ann = view.annotation as? CameraAnnotation else { return }
            if newState == .ending || newState == .canceling { // drop end
                parent.onDragEnd(ann.id, ann.coordinate)
            }
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            let center = mapView.region.center
            DispatchQueue.main.async { self.parent.centerCoordinate = center }
        }
    }
}

struct MapScreen: View {
    @StateObject private var db = CameraDatabase()
    @StateObject private var locationManager = LocationManager()

    @State private var centerCoordinate: CLLocationCoordinate2D = CLLocationCoordinate2D(latitude: 37.3349, longitude: -122.0090)
    @State private var programmaticCenter: CLLocationCoordinate2D? = nil

    var body: some View {
        NavigationStack {
            MapViewRepresentable(
                cameraLocations: $db.items,
                centerCoordinate: $centerCoordinate,
                programmaticCenter: $programmaticCenter,
                showsUserLocation: true,
                onDragEnd: { id, newCoord in
                    db.update(id: id, to: newCoord)
                }
            )
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle("Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        db.add(at: centerCoordinate)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add camera at center")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        if let coord = locationManager.userLocation?.coordinate {
                            programmaticCenter = coord
                        }
                    } label: {
                        Image(systemName: "location.fill")
                    }
                    .accessibilityLabel("Center on my location")
                }
            }
            .onReceive(locationManager.$userLocation.compactMap { $0 }) { loc in
                // Center to user's location the first time we get it
                if centerCoordinate.latitude == 37.3349 && centerCoordinate.longitude == -122.0090 {
                    centerCoordinate = loc.coordinate
                }
            }
        }
    }
}

struct MeetingsScreen: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Upcoming meetings will appear here.")
                }
            }
            .navigationTitle("Meetings")
        }
    }
}

struct ActionBoardScreen: View {
    var body: some View {
        NavigationStack {
            List {
                Section(header: Text("Get Involved")) {
                    NavigationLink {
                        CameraCaptureView()
                    } label: {
                        Label("Detect & Report (Redacted)", systemImage: "camera.viewfinder")
                    }
                    Text("Actions and volunteer roles will appear here.")
                }
            }
            .navigationTitle("Take Action")
        }
    }
}

struct ForumHomeScreen: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Community threads will appear here.")
                }
            }
            .navigationTitle("Forum")
        }
    }
}

struct ProfileScreen: View {
    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    LabeledContent("Role") { Text("User") }
                    Button {
                        // TODO: Implement Sign in with Apple
                    } label: {
                        HStack {
                            Image(systemName: "applelogo")
                            Text("Sign in with Apple")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                Section("Privacy Tools") {
                    NavigationLink {
                        ContactCompanyView()
                    } label: {
                        Label("Contact & Opt-Out", systemImage: "envelope")
                    }
                    NavigationLink {
                        OptOutFormView()
                    } label: {
                        Label("Opt-Out Form (PDF & Log)", systemImage: "doc.richtext")
                    }
                }
                Section("Safety & Disclaimer") {
                    Text("Flock Off supports lawful civic engagement only. Do not tamper with devices or evade lawful orders.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Profile")
        }
    }
}

#Preview {
    ContentView()
}

