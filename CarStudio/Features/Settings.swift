import SwiftUI
import WeatherKit

struct WeatherPage: View {
  @EnvironmentObject var d: Drive
  @Environment(\.colorScheme) var scheme
  var body: some View {
    List {
      if !d.weatherError.isEmpty { Text(d.weatherError) }
      if let weather = d.weather, let mark = d.credit {
        let current = weather.currentWeather
        Label(
          current.temperature.converted(to: .celsius).formatted() + " · "
            + current.condition.description, systemImage: current.symbolName)
        if let day = weather.dailyForecast.forecast.first {
          LabeledContent("Precipitation", value: day.precipitationChance.formatted(.percent))
          if let date = day.sun.sunrise {
            LabeledContent("Sunrise", value: date.formatted(date: .omitted, time: .shortened))
          }
          if let date = day.sun.sunset {
            LabeledContent("Sunset", value: date.formatted(date: .omitted, time: .shortened))
          }
        }
        Link(destination: mark.legalPageURL) {
          AsyncImage(url: scheme == .dark ? mark.combinedMarkLightURL : mark.combinedMarkDarkURL) {
            img in
            img.resizable().scaledToFit()
          } placeholder: {
            Text("Apple Weather")
          }.frame(height: 24)
          Text("Weather sources")
        }
      }
      Button("Refresh") { Task { await d.loadWeather() } }
    }.navigationTitle(d.city.isEmpty ? "Weather" : d.city).task { await d.loadWeather() }
  }
}
struct SettingsPage: View {
  @EnvironmentObject var d: Drive
  @EnvironmentObject var r: Routes
  @EnvironmentObject var a: Audio
  @EnvironmentObject var b: Browser
  @EnvironmentObject var store: Library
  @AppStorage("layout") var layout = Layout.split.rawValue
  @AppStorage("split") var split = 0.5
  @AppStorage("order") var order = 0
  @AppStorage("language") var language = "en"
  @AppStorage("theme") var theme = "Midnight Black"
  @AppStorage("accent") var accent = 0
  @AppStorage("miles") var miles = false
  @AppStorage("awake") var awake = false
  @AppStorage("details") var details = true
  @AppStorage("instruments") var instruments = true
  @AppStorage("mapType") var map = "Standard"
  @AppStorage("traffic") var traffic = true
  @AppStorage("tolls") var tolls = false
  @AppStorage("highways") var highways = false
  @AppStorage("navigation") var nav = "Apple Maps"
  @State private var confirm = false
  var body: some View {
    Form {
      Section("Dashboard") {
        Picker("Layout", selection: $layout) {
          ForEach(Layout.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
        }
        if layout == Layout.custom.rawValue {
          Picker("Panel order", selection: $order) {
            ForEach(0..<6, id: \.self) { i in
              Text(Dashboard.allOrders[i].map(\.rawValue).joined(separator: " · ")).tag(i)
            }
          }
          Slider(value: $split, in: 0.28...0.72).accessibilityLabel("Primary panel size")
          Button("Save layout") {
            store.add(
              "layout", "Layout \(store.all("layout").count+1)", UUID().uuidString,
              extra: "\(order),\(split)")
          }
          ForEach(store.all("layout")) { e in
            Button(e.title) {
              let v = e.extra.components(separatedBy: ",")
              order = Int(v.first ?? "") ?? 0
              split = Double(v.last ?? "") ?? 0.5
            }.swipeActions { Button("Delete", role: .destructive) { store.remove(e) } }
          }
        }
        Button("Reset layout") {
          layout = "Balanced"
          order = 0
          split = 0.5
        }
        Picker("Theme", selection: $theme) { ForEach(Theme.names, id: \.self) { Text($0).tag($0) } }
        Stepper(
          accent == 0 ? "Theme accent" : "Hue · \(accent)°", value: $accent, in: 0...360, step: 15)
        Toggle("Show status details", isOn: $details)
        Toggle("GPS speed estimate", isOn: $instruments)
        Toggle("Keep awake during a trip", isOn: $awake)
        Toggle("Use miles", isOn: $miles)
        Picker("Language · preview", selection: $language) {
          Text("English").tag("en")
          Text("हिन्दी").tag("hi")
          Text("मराठी").tag("mr")
        }
      }
      Section("Maps") {
        Picker("Navigation", selection: $nav) {
          ForEach(["Apple Maps", "Google Maps", "Waze"], id: \.self) { Text($0).tag($0) }
        }
        Picker("Map style", selection: $map) {
          ForEach(["Standard", "Satellite", "Hybrid"], id: \.self) { Text($0).tag($0) }
        }
        Toggle("Traffic", isOn: $traffic)
        Toggle("Avoid tolls in preview", isOn: $tolls)
        Toggle("Avoid highways in preview", isOn: $highways)
        NavigationLink("Trip computer") { TripPage() }
        NavigationLink("Weather") { WeatherPage() }
      }
      Section("Apps") {
        NavigationLink("Browser") { BrowserList() }
        NavigationLink("Music") { MusicLibrary() }
        NavigationLink("YouTube") { VideoPage() }
        NavigationLink("Apple CarPlay") {
          List {
            Text(
              "On iPhone, open Settings → General → CarPlay, then choose your vehicle. On compatible systems, add the Car Studio widget under Widgets."
            )
            Text(
              "The dedicated audio scene requires an Apple-approved audio build. Import audio before connecting. Maps and media use the system dashboard. Web and video remain on the parked phone."
            )
            Text("Audio output · " + d.output)
          }.navigationTitle("CarPlay")
        }
      }
      Section("Privacy and storage") {
        Link("System permissions", destination: URL(string: UIApplication.openSettingsURLString)!)
        Text(
          "Trips, favorites and imported files stay on this device. Websites, map searches, weather and music requests contact their providers. Private tabs use temporary site storage."
        )
        Button("Delete app data", role: .destructive) { confirm = true }
      }
      Section("Car Studio · 1.0") {
        Text(
          "Use only while safely parked for setup and entertainment. You are responsible for rights to imported audio and streams."
        )
        Link("YouTube terms", destination: URL(string: "https://www.youtube.com/t/terms")!)
        Link("Google privacy", destination: URL(string: "https://policies.google.com/privacy")!)
        Link("Apple privacy", destination: URL(string: "https://www.apple.com/privacy/")!)
      }
    }.navigationTitle("Settings").confirmationDialog(
      "Delete all saved data and imported audio?", isPresented: $confirm
    ) {
      Button("Delete everything", role: .destructive) {
        a.stop()
        a.catalog = []
        a.error = ""
        a.shuffle = false
        a.looping = false
        if FileManager.default.fileExists(atPath: a.folder.path) {
          do { try FileManager.default.removeItem(at: a.folder) } catch {
            store.message = error.localizedDescription
            return
          }
        }
        d.trip(save: false)
        store.shareTrip(nil)
        b.erase()
        b.pins = Browser.defaults
        store.clear()
        r.clear()
        r.results = []
        d.lock()
        if let id = Bundle.main.bundleIdentifier {
          UserDefaults.standard.removePersistentDomain(forName: id)
        }
      }
    }
  }
}
