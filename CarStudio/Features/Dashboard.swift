import MapKit
import SwiftUI
import WeatherKit

struct Dashboard: View {
  @EnvironmentObject var drive: Drive
  @EnvironmentObject var browser: Browser
  @Environment(\.colorScheme) var scheme
  @AppStorage("layout") var layout = Layout.split.rawValue
  @AppStorage("split") var fraction = 0.5
  @AppStorage("order") var order = 0
  @AppStorage("details") var details = true
  @State private var start: Double?
  var mode: Layout { Layout(rawValue: layout) ?? .split }
  var panels: [Panel] {
    guard mode == .custom else { return mode.panels }
    return customOrders[order % 6]
  }
  static let allOrders: [[Panel]] = [
    [.map, .web, .music], [.map, .music, .web], [.music, .map, .web], [.music, .web, .map],
    [.web, .map, .music], [.web, .music, .map],
  ]
  var customOrders: [[Panel]] { Self.allOrders }
  var body: some View {
    VStack(spacing: 4) {
      bar
      GeometryReader { proxy in
        let s = proxy.size
        let wide = s.width > s.height
        if let p = drive.expanded, drive.parked {
          card(p)
        } else if !drive.parked {
          if wide {
            HStack(spacing: 10) {
              card(.map).frame(width: s.width * 0.58)
              card(.music)
            }
          } else {
            VStack(spacing: 10) {
              card(.map)
              card(.music).frame(height: min(230, s.height * 0.36))
            }
          }
        } else if mode == .columns && wide {
          HStack(spacing: 8) {
            card(.web).frame(width: (s.width - 16) * 0.3)
            card(.map)
            card(.music).frame(width: (s.width - 16) * 0.3)
          }
        } else if wide {
          HStack(spacing: 0) {
            card(panels[0]).frame(
              width: min(s.width - 224, max(190, (s.width - 10) * mode.fraction(fraction))))
            divider(s.width, true)
            VStack(spacing: 8) {
              card(panels[1]).frame(height: (s.height - 8) / 2)
              card(panels[2])
            }
          }
        } else {
          VStack(spacing: 0) {
            card(panels[0]).frame(
              height: max(
                92, min(s.height - 278, max(150, (s.height - 18) * mode.fraction(fraction)))))
            divider(s.height, false)
            card(panels[1]).frame(
              height: max(
                80,
                (s.height
                  - max(
                    92, min(s.height - 278, max(150, (s.height - 18) * mode.fraction(fraction))))
                  - 18) / 2))
            Spacer().frame(height: 8)
            card(panels[2])
          }
        }
      }
    }
    .padding(.horizontal, 10).padding(.bottom, 8)
    .background(
      LinearGradient(
        colors: scheme == .dark
          ? [Color(red: 0.05, green: 0.09, blue: 0.15), Color(red: 0.02, green: 0.03, blue: 0.06)]
          : [Color(.systemGray6), .white], startPoint: .topLeading, endPoint: .bottomTrailing
      ).ignoresSafeArea()
    )
    .ignoresSafeArea(.keyboard)
    .statusBarHidden(true)
  }
  var bar: some View {
    HStack(spacing: 4) {
      Image(systemName: "location.north.fill").foregroundStyle(.tint).rotationEffect(.degrees(32))
      ViewThatFits {
        Text("CAR STUDIO").font(.caption.bold()).tracking(1.5)
        Text("CS").bold()
      }
      Spacer(minLength: 3)
      if details {
        ViewThatFits {
          HStack {
            Text(drive.city)
            Text(drive.now, format: .dateTime.weekday().day().month())
            Image(systemName: drive.online ? "network" : "wifi.slash")
            if UIDevice.current.batteryLevel >= 0 {
              Text("\(Int(UIDevice.current.batteryLevel*100))%")
              Image(
                systemName: UIDevice.current.batteryState == .charging
                  ? "battery.100.bolt" : "battery.100")
            }
            Text(drive.output).lineLimit(1)
          }.fixedSize()
          Image(systemName: drive.fix != nil ? "location.fill" : "location.slash")
          Color.clear.frame(width: 0)
        }.font(.caption).foregroundStyle(.secondary)
      }
      Text(drive.now, style: .time).font(.subheadline.bold()).monospacedDigit().fixedSize()
      Spacer(minLength: 3)
      if drive.parked {
        if details, UIDevice.current.orientation.isLandscape,
          let current = drive.weather?.currentWeather
        {
          Image(systemName: current.symbolName)
          Text(current.temperature.converted(to: .celsius).formatted()).font(.caption2)
        }
        Button {
          drive.lock()
        } label: {
          Label(drive.demo ? "Demo" : "Drive", systemImage: "steeringwheel").font(.caption.bold())
            .padding(.horizontal, 10).frame(height: 44)
        }.accessibilityIdentifier("drive")
        Button {
          drive.screen = .settings
        } label: {
          Glyph("gearshape", "Settings")
        }
      } else {
        Button {
          drive.screen = .park
        } label: {
          Label(
            drive.safety.connected ? "CarPlay" : "Parked?", systemImage: "parkingsign.circle.fill"
          ).font(.subheadline.bold()).frame(height: 44)
        }.disabled(drive.safety.connected).accessibilityIdentifier("park")
      }
    }.lineLimit(1).frame(height: 44)
  }
  func divider(_ length: CGFloat, _ wide: Bool) -> some View {
    ZStack {
      Color.clear
      if mode == .custom {
        Capsule().fill(.secondary).frame(width: wide ? 4 : 38, height: wide ? 38 : 4)
      }
    }.frame(width: wide ? 10 : nil, height: wide ? nil : 10)
      .contentShape(Rectangle().inset(by: -8))
      .gesture(
        DragGesture(coordinateSpace: .global).onChanged { drag in
          guard mode == .custom else { return }
          if start == nil { start = fraction }
          fraction = mode.fraction(
            (start ?? 0.5) + (wide ? drag.translation.width : drag.translation.height)
              / max(1, length))
        }.onEnded { _ in start = nil })
  }
  func card(_ p: Panel) -> some View {
    Group {
      switch p {
      case .map: MapCard()
      case .web: WebCard(tab: browser.tab).id(ObjectIdentifier(browser.tab))
      case .music: PlayerCard()
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(scheme == .dark ? Color(red: 0.085, green: 0.117, blue: 0.17) : Color.white)
    .clipShape(RoundedRectangle(cornerRadius: 21))
    .overlay(RoundedRectangle(cornerRadius: 21).stroke(.primary.opacity(0.09), lineWidth: 1))
    .accessibilityElement(children: .contain).accessibilityIdentifier(p.rawValue)
  }
}
struct Welcome: View {
  @EnvironmentObject var drive: Drive
  @AppStorage("welcome") var welcomed = false
  var body: some View {
    ScrollView {
      VStack(spacing: 18) {
        Image("Mark").resizable().frame(width: 86, height: 86).clipShape(
          RoundedRectangle(cornerRadius: 21))
        Text("Car Studio").font(.largeTitle.bold())
        Text("Your Drive. Your Music. Your World.").foregroundStyle(.secondary)
        Text(
          "Start in driving mode. To use the browser or video on your iPhone, park safely first. Location and motion readings help limit distractions. They cannot verify that you are parked."
        )
        Button("Enable location and motion") { drive.request() }.buttonStyle(.bordered)
        Button("Open dashboard") { welcomed = true }.buttonStyle(.borderedProminent)
          .accessibilityIdentifier("open")
        Text(
          "Location is used in the foreground. Trips are saved only when you choose to save them."
        ).font(.footnote).foregroundStyle(.secondary)
      }.multilineTextAlignment(.center).padding(28).frame(maxWidth: 500).frame(maxWidth: .infinity)
    }
  }
}
struct Park: View {
  @EnvironmentObject var d: Drive
  @EnvironmentObject var r: Routes
  var body: some View {
    List {
      Section("Stationary check") {
        Label(d.fix == nil ? "Waiting for location" : "Location received", systemImage: "location")
        Label(
          d.safety.motionStationary ? "Stationary motion reading" : "Stationary reading required",
          systemImage: "sensor")
        Text(
          "Park safely and wait for several recent GPS readings. Allow Motion & Fitness and precise location. If readings are unavailable, driving mode stays on."
        ).font(.footnote)
        Button("Location and motion access") { d.request() }
        Link("Open iPhone settings", destination: URL(string: UIApplication.openSettingsURLString)!)
        if d.vehicleAudio {
          Text("Disconnect the CarPlay audio route to use the parked dashboard.")
        }
        Button("I am safely parked") { d.confirm() }.disabled(
          !d.safety.eligible(d.now) || d.vehicleAudio)
      }
      #if DEBUG && targetEnvironment(simulator)
        Button("Pune demo · Simulator only") {
          d.screen = nil
          d.demo = true
          d.parked = true
          r.camera = .region(
            .init(
              center: .init(latitude: 18.5204, longitude: 73.8567), latitudinalMeters: 9500,
              longitudinalMeters: 9500))
        }
      #endif
    }.navigationTitle("Parked dashboard")
  }
}
