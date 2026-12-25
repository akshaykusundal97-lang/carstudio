import MapKit
import SwiftUI

struct Place: Identifiable {
  let id = UUID()
  var name: String
  var point: CLLocationCoordinate2D
  var address = ""
  var key: String { "\(point.latitude),\(point.longitude)" }
  init(_ name: String, _ point: CLLocationCoordinate2D, _ address: String = "") {
    self.name = name
    self.point = point
    self.address = address
  }
  init?(_ entry: Entry) {
    let values = entry.value.split(separator: ",").compactMap { Double($0) }
    guard values.count == 2 else { return nil }
    self.init(entry.title, .init(latitude: values[0], longitude: values[1]), entry.extra)
  }
}
@MainActor final class Routes: ObservableObject {
  @Published var camera: MapCameraPosition = .userLocation(fallback: .automatic)
  @Published var destination: Place?
  @Published var results = [Place]()
  @Published var options = [MKRoute]()
  @Published var choice = 0
  @Published var loading = false
  @Published var issue = ""
  var route: MKRoute? { options.indices.contains(choice) ? options[choice] : nil }
  private(set) var demoRoute = false
  private var token = UUID()
  private var directions: MKDirections?
  private var search: MKLocalSearch?
  func find(_ query: String, near location: CLLocation?) async {
    cancelPending()
    let current = token
    let req = MKLocalSearch.Request()
    req.naturalLanguageQuery = query
    if let location {
      req.region = .init(
        center: location.coordinate, latitudinalMeters: 25000, longitudinalMeters: 25000)
    }
    let job = MKLocalSearch(request: req)
    search = job
    loading = true
    results = []
    defer { if token == current { loading = false } }
    do {
      let response = try await job.start()
      guard token == current else { return }
      results = response.mapItems.map {
        Place($0.name ?? query, $0.placemark.coordinate, $0.placemark.title ?? "")
      }
      if results.isEmpty { issue = "No matches. Try a more specific area." }
    } catch { if token == current { issue = error.localizedDescription } }
  }
  func cancelPending() {
    token = UUID()
    directions?.cancel()
    search?.cancel()
    loading = false
    issue = ""
  }
  func clear() {
    cancelPending()
    options = []
    destination = nil
    demoRoute = false
    camera = .userLocation(fallback: .automatic)
  }
  func preview(_ place: Place, from origin: CLLocation?, demo: Bool) async {
    clear()
    let current = token
    destination = place
    demoRoute = demo
    camera = .region(.init(center: place.point, latitudinalMeters: 3000, longitudinalMeters: 3000))
    if !demo { Library.shared.add("recent", place.name, place.key, extra: place.address) }
    let req = MKDirections.Request()
    if demo {
      req.source = MKMapItem(
        placemark: MKPlacemark(coordinate: .init(latitude: 18.5204, longitude: 73.8567)))
    } else if let origin, abs(origin.timestamp.timeIntervalSinceNow) < 30 {
      req.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.coordinate))
    } else {
      issue = "Waiting for a current GPS fix. Select the place again or open Maps."
      return
    }
    req.destination = MKMapItem(placemark: MKPlacemark(coordinate: place.point))
    req.transportType = .automobile
    req.requestsAlternateRoutes = true
    if UserDefaults.standard.bool(forKey: "tolls") { req.tollPreference = .avoid }
    if UserDefaults.standard.bool(forKey: "highways") { req.highwayPreference = .avoid }
    let job = MKDirections(request: req)
    directions = job
    loading = true
    defer { if current == token { loading = false } }
    do {
      let response = try await job.calculate()
      guard current == token else { return }
      options = response.routes
      select(0)
      if options.isEmpty { issue = "No driving routes available." }
    } catch { if current == token { issue = error.localizedDescription } }
  }
  func select(_ index: Int) {
    choice = index
    if let r = route {
      let b = r.polyline.boundingMapRect
      camera = .rect(b.insetBy(dx: -max(100, b.width * 0.2), dy: -max(100, b.height * 0.45)))
    }
  }
  func go(_ p: Place) {
    let provider = UserDefaults.standard.string(forKey: "navigation")
    if provider == "Google Maps" || provider == "Waze" {
      let link =
        provider == "Waze"
        ? "https://waze.com/ul?ll=\(p.key)&navigate=yes"
        : "https://www.google.com/maps/dir/?api=1&destination=\(p.key)&travelmode=driving"
      if let url = URL(string: link) { UIApplication.shared.open(url) }
    } else {
      let item = MKMapItem(placemark: MKPlacemark(coordinate: p.point))
      item.name = p.name
      item.openInMaps(launchOptions: [
        MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
      ])
    }
  }
}
