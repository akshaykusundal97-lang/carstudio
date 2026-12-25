import MapKit
import SwiftUI

struct MapCard: View {
  @EnvironmentObject var d: Drive
  @EnvironmentObject var r: Routes
  @AppStorage("mapType") var style = "Standard"
  @AppStorage("traffic") var traffic = true
  @AppStorage("instruments") var instruments = true
  var mapStyle: MapStyle {
    if style == "Satellite" { return .imagery }
    if style == "Hybrid" { return .hybrid(showsTraffic: traffic) }
    return .standard(elevation: .realistic, showsTraffic: traffic)
  }
  var body: some View {
    Map(position: $r.camera, interactionModes: d.parked ? .all : []) {
      if !d.demo && d.fix != nil { UserAnnotation() }
      if let p = r.destination { Marker(p.name, coordinate: p.point).tint(.orange) }
      if let route = r.route {
        MapPolyline(route.polyline).stroke(.blue, lineWidth: 6)
      }
    }.mapStyle(mapStyle)
      .mapControls {
        MapCompass()
        MapScaleView()
      }
      .overlay(alignment: .topLeading) {
        HStack(spacing: 0) {
          if d.parked {
            Button {
              d.screen = .places
            } label: {
              HStack(spacing: 0) {
                Glyph("magnifyingglass", "Destination search")
                ViewThatFits {
                  Text("Where to?").font(.subheadline.bold()).fixedSize()
                  EmptyView()
                }
              }
            }.accessibilityIdentifier("places")
            Expand(.map)
          } else if instruments {
            Text(d.speed + " " + d.unit + " · GPS").font(.subheadline.bold()).padding(.leading, 10)
          }
          Button {
            if d.fix == nil { d.request() }
            r.camera = .userLocation(fallback: .automatic)
          } label: {
            Glyph("location.fill", "Recenter map")
          }
        }.background(.regularMaterial, in: Capsule()).padding(8)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if let p = r.destination {
          HStack(spacing: 5) {
            VStack(alignment: .leading, spacing: 3) {
              Text((r.demoRoute ? "DEMO · " : "PREVIEW · ") + p.name).font(.caption.bold())
                .lineLimit(1)
              if let route = r.route {
                let time = route.expectedTravelTime
                Text(
                  "\(max(1,Int(time/60))) min · \(Input.distance(route.distance,miles:d.miles)) · \(d.now.addingTimeInterval(time).formatted(date:.omitted,time:.shortened))"
                )
                .font(.caption).minimumScaleFactor(0.7).lineLimit(1)
              } else if r.loading {
                ProgressView()
              } else {
                Text(r.issue).font(.caption2).lineLimit(2)
              }
            }
            Spacer(minLength: 0)
            if r.options.count > 1 && d.parked {
              Button {
                r.select((r.choice + 1) % r.options.count)
              } label: {
                Glyph("arrow.triangle.swap", "Next route")
              }
            }
            Button("Go") { r.go(p) }.buttonStyle(.borderedProminent).disabled(d.demo)
            Button {
              r.clear()
            } label: {
              Glyph("xmark", "Clear route")
            }
          }.padding(.leading, 10).padding(.vertical, 4).background(.regularMaterial)
        }
      }
  }
}
struct Places: View {
  @EnvironmentObject var d: Drive
  @EnvironmentObject var r: Routes
  @EnvironmentObject var store: Library
  @State private var query = ""
  @State private var customName = ""
  @State private var editing: Place?
  let categories = [
    "Petrol pumps", "EV charging", "Restaurants", "Cafes", "Hospitals", "Hotels", "Parking", "ATMs",
    "Car service",
  ]
  func search(_ term: String) {
    query = term
    let origin = d.demo ? CLLocation(latitude: 18.5204, longitude: 73.8567) : d.fix
    Task { await r.find(term, near: origin) }
  }
  func row(_ p: Place) -> some View {
    HStack {
      Button {
        d.screen = nil
        Task { await r.preview(p, from: d.fix, demo: d.demo) }
      } label: {
        VStack(alignment: .leading) {
          Text(p.name)
          if !p.address.isEmpty { Text(p.address).font(.caption).foregroundStyle(.secondary) }
        }
      }
      Spacer()
      Menu {
        Button("Save") { store.add("place", p.name, p.key, extra: p.address) }
        Button("Name this place") {
          customName = p.name
          editing = p
        }
        ForEach(["Home", "Office"], id: \.self) { label in
          Button("Set as " + label) {
            for old in store.all("place") where old.title == label { store.remove(old) }
            store.add("place", label, p.key, extra: p.name)
          }
        }
        if let old = store.all("place").first(where: { $0.value == p.key }) {
          Button("Remove saved place", role: .destructive) { store.remove(old) }
        }
      } label: {
        Glyph("ellipsis.circle", "Save or remove")
      }
    }.buttonStyle(.borderless)
  }
  var body: some View {
    List {
      if r.loading { ProgressView() }
      if !r.issue.isEmpty { Text(r.issue).foregroundStyle(.secondary) }
      ForEach(r.results) { p in row(p) }
      if d.demo {
        Section("Pune · Demo locations") {
          ForEach(
            [
              "Pune Railway Station", "Pune Airport", "Hinjawadi IT Park", "Koregaon Park", "Baner",
              "Lonavala", "Mahabaleshwar",
            ], id: \.self
          ) { name in Button(name) { search(name) } }
        }
      }
      Section("Saved places") {
        ForEach(store.all("place")) { e in if let p = Place(e) { row(p) } }
      }
      Section("Nearby") {
        ForEach(categories, id: \.self) { category in Button(category) { search(category) } }
      }
      Section("Recent") {
        ForEach(store.all("recent")) { e in if let p = Place(e) { row(p) } }
        Button("Clear recent destinations") { store.clear("recent") }
      }
    }.searchable(text: $query, prompt: "Place or address").onSubmit(of: .search) { search(query) }
      .navigationTitle("Route preview")
      .alert(
        "Save place",
        isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })
      ) {
        TextField("Name", text: $customName)
        Button("Save") {
          if let p = editing { store.add("place", customName, p.key, extra: p.address) }
        }
        Button("Cancel", role: .cancel) {}
      }
  }
}
struct TripPage: View {
  @EnvironmentObject var d: Drive
  @EnvironmentObject var store: Library
  var body: some View {
    List {
      Section("Foreground GPS estimates") {
        LabeledContent("Speed", value: d.speed + " " + d.unit)
        LabeledContent("Distance", value: Input.distance(d.meters, miles: d.miles))
        LabeledContent("Time · min:sec", value: Input.time(d.elapsed))
        LabeledContent(
          "Average",
          value: String(
            format: "%.1f %@", d.meters / max(1, d.elapsed) * (d.miles ? 2.23694 : 3.6), d.unit))
        if let fix = d.fix {
          LabeledContent("Accuracy", value: "±\(Int(fix.horizontalAccuracy)) m")
          if fix.verticalAccuracy >= 0 {
            LabeledContent("Altitude", value: "\(Int(fix.altitude)) m")
          }
          if fix.course >= 0 { LabeledContent("Course", value: "\(Int(fix.course))°") }
        }
        if d.started == nil {
          Button("Start trip") { d.started = .now }.disabled(d.fix == nil || d.demo)
        } else {
          Button("Finish and save") { d.trip(save: true) }
          Button("Discard trip", role: .destructive) { d.trip(save: false) }
        }
        Text(
          "Only foreground distance is measured. Time includes stops and time spent in other apps."
        ).font(.caption)
      }
      Section("Saved trips") {
        ForEach(store.all("trip")) { e in LabeledContent(e.title, value: e.date.formatted()) }
        Button("Delete history", role: .destructive) {
          store.clear("trip")
          store.shareTrip(nil)
        }
      }
    }.navigationTitle("Trip computer")
  }
}
