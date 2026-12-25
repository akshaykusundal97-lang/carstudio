import AVFoundation
@preconcurrency import CoreLocation
@preconcurrency import CoreMotion
import Network
import SwiftUI
import WeatherKit

enum Sheet: String, Identifiable {
  case settings, places, library, video, trip, browser, weather, park
  var id: String { rawValue }
}
@MainActor final class Drive: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate
{
  static let shared = Drive()
  @Published var screen: Sheet?
  @Published var expanded: Panel?
  @Published var parked = false
  @Published var clipID: String?
  @Published var demo = false
  @Published var safety = Safety()
  @Published var fix: CLLocation?
  @Published var city = ""
  @Published var permission = CLAuthorizationStatus.notDetermined
  @Published var now = Date()
  @Published var online = true
  @Published var started: Date?
  @Published var meters = 0.0
  @Published var weather: Weather?
  @Published var credit: WeatherAttribution?
  @Published var weatherError = ""
  private let gps = CLLocationManager()
  private let motion = CMMotionActivityManager()
  private let network = NWPathMonitor()
  private var last: CLLocation?
  private var named: CLLocation?
  private var active = false
  private var updating = false
  var miles: Bool { UserDefaults.standard.bool(forKey: "miles") }
  var speed: String {
    guard let fix, abs(fix.timestamp.timeIntervalSinceNow) < 12, fix.speed >= 0 else { return "–" }
    return String(format: "%.0f", fix.speed * (miles ? 2.23694 : 3.6))
  }
  var unit: String { miles ? "mph" : "km/h" }
  var vehicleAudio: Bool {
    AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .carAudio }
  }
  var output: String {
    AVAudioSession.sharedInstance().currentRoute.outputs.first?.portName ?? "No output"
  }
  var elapsed: TimeInterval { started.map { max(0, now.timeIntervalSince($0)) } ?? 0 }
  var summary: String { Input.distance(meters, miles: miles) + " · " + Input.time(elapsed) }
  override init() {
    super.init()
    gps.delegate = self
    gps.desiredAccuracy = kCLLocationAccuracyBest
    gps.activityType = .automotiveNavigation
    UIDevice.current.isBatteryMonitoringEnabled = true
    network.pathUpdateHandler = { [weak self] path in
      let available = path.status == .satisfied
      Task { @MainActor in self?.online = available }
    }
    network.start(queue: DispatchQueue(label: "studio.path"))
  }
  func foreground(_ on: Bool) {
    active = on
    if on {
      begin()
    } else {
      gps.stopUpdatingLocation()
      motion.stopActivityUpdates()
      updating = false
      last = nil
      safety.motionStationary = false
      lock()
    }
  }
  func request() {
    if gps.authorizationStatus == .notDetermined {
      gps.requestWhenInUseAuthorization()
    } else if [.denied, .restricted].contains(gps.authorizationStatus) {
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
    } else {
      begin()
    }
  }
  private func begin() {
    permission = gps.authorizationStatus
    guard active, [.authorizedAlways, .authorizedWhenInUse].contains(permission) else { return }
    gps.startUpdatingLocation()
    guard !updating, CMMotionActivityManager.isActivityAvailable() else { return }
    updating = true
    motion.startActivityUpdates(to: .main) { [weak self] sample in
      let still =
        sample?.stationary == true && sample?.automotive == false && sample?.confidence != .low
      Task { @MainActor in
        guard let self, self.active else { return }
        self.safety.motionStationary = still
        if !still && !self.demo { self.lock() }
      }
    }
  }
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    begin()
    if ![.authorizedAlways, .authorizedWhenInUse].contains(permission) {
      fix = nil
      city = ""
      weather = nil
      named = nil
      if !demo { lock() }
    }
  }
  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    if !demo { lock() }
  }
  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard active, let x = locations.last, abs(x.timestamp.timeIntervalSinceNow) < 12,
      x.horizontalAccuracy >= 0
    else { return }
    fix = x
    safety.sample(speed: x.speed, accuracy: x.horizontalAccuracy, time: x.timestamp)
    tick()
    if started != nil, x.horizontalAccuracy < 35 {
      if let last, x.speed > 0.8 {
        let d = last.distance(from: x)
        if d > 3 && d < 90 * x.timestamp.timeIntervalSince(last.timestamp) { meters += d }
      }
      last = x
    }
    if named == nil || (named?.distance(from: x) ?? 0) > 5000 {
      named = x
      Task {
        let place = try? await CLGeocoder().reverseGeocodeLocation(x)
        if named === x { city = place?.first?.locality ?? "" }
      }
    }
  }
  func tick() {
    now = .now
    if parked && (!demo && !safety.parked(now) || safety.connected || vehicleAudio) { lock() }
  }
  func confirm() {
    guard !vehicleAudio, safety.eligible(.now) else { return }
    safety.confirmed = true
    screen = nil
    parked = true
  }
  func lock() {
    safety.reset()
    clipID = nil
    if parked || safety.connected {
      screen = nil
      expanded = nil
    }
    parked = false
    demo = false
  }
  func connect(_ value: Bool) {
    safety.connected = value
    lock()
  }
  func trip(save: Bool) {
    if save && started != nil {
      Library.shared.add("trip", summary, UUID().uuidString)
      Library.shared.shareTrip(summary)
    }
    started = nil
    meters = 0
    last = nil
  }
  func loadWeather() async {
    #if STUDIO_WEATHER
      guard let fix else {
        weatherError = "Enable location first."
        return
      }
      do {
        credit = try await WeatherService.shared.attribution
        weather = try await WeatherService.shared.weather(for: fix)
        weatherError = ""
      } catch { weatherError = error.localizedDescription }
    #else
      weatherError =
        "WeatherKit requires the WeatherKit capability and an enabled app ID. See the setup guide."
    #endif
  }
}
