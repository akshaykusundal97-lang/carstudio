import Combine
import MapKit
import SwiftUI
import WebKit

@main @MainActor struct CarStudioApp: App {
  @StateObject private var drive = Drive.shared
  @StateObject private var store = Library.shared
  @StateObject private var audio = Audio.shared
  @StateObject private var routes = Routes()
  @StateObject private var browser = Browser()
  @Environment(\.scenePhase) var phase
  @AppStorage("theme") private var theme = "Midnight Black"
  @AppStorage("language") private var language = "en"
  @AppStorage("accent") private var custom = 0
  @AppStorage("welcome") private var welcomed = false
  @AppStorage("awake") private var awake = false
  var body: some Scene {
    WindowGroup {
      Group {
        if welcomed { Dashboard() } else { Welcome() }
      }
      .sheet(item: $drive.screen) { screen in
        NavigationStack {
          Group {
            switch screen {
            case .park: Park()
            case .places: Places()
            case .settings: SettingsPage()
            case .browser: BrowserList()
            case .library: MusicLibrary()
            case .video: VideoPage()
            case .trip: TripPage()
            case .weather: WeatherPage()
            }
          }
          .navigationBarTitleDisplayMode(.inline)
          .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { drive.screen = nil } }
          }
        }
        .presentationDragIndicator(.visible)
      }
      .environmentObject(drive).environmentObject(routes).environmentObject(browser)
      .environmentObject(audio).environmentObject(store)
      .environment(\.locale, Locale(identifier: language))
      .preferredColorScheme(
        theme == "Automatic" ? nil : (theme == "Minimal White" ? .light : .dark)
      )
      .tint(
        custom == 0
          ? Theme.color(theme) : Color(hue: Double(custom) / 360, saturation: 0.8, brightness: 0.9)
      )
      .onAppear {
        drive.foreground(phase == .active)
        #if DEBUG && targetEnvironment(simulator)
          if ProcessInfo.processInfo.arguments.contains("-demo") {
            welcomed = true
            drive.demo = true
            drive.parked = true
            routes.camera = .region(
              .init(
                center: .init(latitude: 18.5204, longitude: 73.8567), latitudinalMeters: 9500,
                longitudinalMeters: 9500))
          }
        #endif
      }
      .onChange(of: phase) { _, p in
        if p != .active { browser.tabs.forEach { $0.suspend() } }
        if p == .background {
          drive.foreground(false)
          UIApplication.shared.isIdleTimerDisabled = false
        }
        if p == .active {
          drive.foreground(true)
          if drive.parked && !browser.tab.home {
            browser.tab.browser.setAllMediaPlaybackSuspended(false, completionHandler: nil)
          }
        }
      }
      .onChange(of: drive.screen) { _, modal in
        if modal != nil {
          browser.tab.suspend()
        } else if drive.parked && !browser.tab.home
          && (drive.expanded == nil || drive.expanded == .web)
        {
          browser.tab.browser.setAllMediaPlaybackSuspended(false, completionHandler: nil)
        }
      }
      .onChange(of: drive.parked) { _, parked in
        if !parked {
          browser.tabs.forEach { $0.suspend() }
          if routes.demoRoute { routes.clear() }
        }
      }
      .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
        drive.tick()
        if audio.song != nil { audio.sync() }
        UIApplication.shared.isIdleTimerDisabled = phase == .active && awake && drive.started != nil
      }
      .alert(
        "Car Studio",
        isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })
      ) {
        Button("OK") { store.message = nil }
      } message: {
        Text(store.message ?? "")
      }
    }
  }
}
enum Theme {
  static let names = [
    "Midnight Black", "Ocean Blue", "Racing Red", "Luxury Gold", "Electric Purple", "Minimal White",
    "Automatic",
  ]
  static func color(_ name: String) -> Color {
    switch name {
    case "Ocean Blue": .blue
    case "Racing Red": .red
    case "Luxury Gold": .yellow
    case "Electric Purple": .purple
    case "Automatic", "Minimal White": .blue
    default: Color(red: 0, green: 0.78, blue: 1)
    }
  }
}
struct Glyph: View {
  var name: String
  var label: String
  init(_ name: String, _ label: String) {
    self.name = name
    self.label = label
  }
  var body: some View {
    Image(systemName: name).font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44)
      .contentShape(Rectangle()).accessibilityLabel(label)
  }
}
struct Expand: View {
  @EnvironmentObject var drive: Drive
  var panel: Panel
  init(_ p: Panel) { panel = p }
  var body: some View {
    Button {
      drive.expanded = drive.expanded == panel ? nil : panel
    } label: {
      Glyph(
        drive.expanded == panel
          ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
        drive.expanded == panel ? "Restore panels" : "Expand " + panel.rawValue)
    }
  }
}
