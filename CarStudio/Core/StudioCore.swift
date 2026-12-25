import Foundation

enum Panel: String, CaseIterable, Codable {
  case map = "Map"
  case web = "Browser"
  case music = "Music"
}
enum Layout: String, CaseIterable, Codable {
  case split = "Balanced"
  case columns = "Three columns"
  case route = "Map focus"
  case audio = "Media focus"
  case custom = "Custom"
  var panels: [Panel] {
    switch self {
    case .columns: [.web, .map, .music]
    case .audio: [.music, .web, .map]
    default: [.map, .web, .music]
    }
  }
  func fraction(_ custom: Double) -> Double {
    switch self {
    case .route: 0.7
    case .audio: 0.65
    case .custom: min(0.72, max(0.28, custom))
    default: 0.5
    }
  }
}
struct Safety: Equatable {
  var connected = false
  var motionStationary = false
  var fixTime: Date?
  var stableSince: Date?
  var confirmed = false
  mutating func sample(speed: Double, accuracy: Double, time: Date) {
    guard accuracy > 0, accuracy <= 50, speed >= 0, speed < 0.7 else {
      reset()
      return
    }
    if let previous = fixTime, time.timeIntervalSince(previous) > 12 || time < previous {
      reset()
    }
    fixTime = time
    if stableSince == nil { stableSince = time }
  }
  mutating func reset() {
    confirmed = false
    fixTime = nil
    stableSince = nil
  }
  func eligible(_ now: Date) -> Bool {
    guard !connected, motionStationary, let fixTime, let stableSince else { return false }
    return (0...12).contains(now.timeIntervalSince(fixTime))
      && fixTime.timeIntervalSince(stableSince) >= 6
  }
  func parked(_ now: Date) -> Bool { confirmed && eligible(now) }
}
enum Input {
  static func address(_ text: String, engine: String = "Google") -> URL? {
    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return nil }
    let typed = value.contains("://")
    if typed || (value.contains(".") && !value.contains(" ")) {
      guard let url = URL(string: typed ? value : "https://" + value),
        url.scheme?.lowercased() == "https", url.host != nil,
        url.user == nil, url.password == nil
      else { return nil }
      return url
    }
    var c = URLComponents(
      string: engine == "DuckDuckGo" ? "https://duckduckgo.com/" : "https://www.google.com/search")
    c?.queryItems = [.init(name: "q", value: value)]
    return c?.url
  }
  static func videoID(_ text: String) -> String? {
    var id = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if let c = URLComponents(string: id), c.scheme == "https", let h = c.host?.lowercased() {
      let parts = c.path.split(separator: "/")
      if h == "youtu.be" {
        id = String(parts.first ?? "")
      } else if h == "youtube.com" || h.hasSuffix(".youtube.com") {
        if parts.count == 2 && ["shorts", "embed", "live"].contains(String(parts[0])) {
          id = String(parts[1])
        } else {
          id = c.queryItems?.first(where: { $0.name == "v" })?.value ?? ""
        }
      } else {
        return nil
      }
    }
    return id.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil ? id : nil
  }
  static func time(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0, seconds < 1e9 else { return "–:––" }
    return String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
  }
  static func step(_ index: Int, by offset: Int, count: Int) -> Int? {
    guard count > 0 else { return nil }
    return ((index + offset) % count + count) % count
  }
  static func distance(_ meters: Double, miles: Bool) -> String {
    String(format: "%.1f %@", meters / (miles ? 1609.344 : 1000), miles ? "mi" : "km")
  }
}
