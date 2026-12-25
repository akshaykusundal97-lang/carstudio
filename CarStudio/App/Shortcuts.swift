import AppIntents
import Foundation

struct DriveIntent: AppIntent {
  static var title: LocalizedStringResource { "Start driving mode" }
  static var openAppWhenRun: Bool { true }
  @MainActor func perform() async throws -> some IntentResult {
    Drive.shared.lock()
    return .result()
  }
}
enum Transport: String, AppEnum {
  case play, pause, next, favorites
  static var typeDisplayRepresentation: TypeDisplayRepresentation { "Playback" }
  static var caseDisplayRepresentations: [Self: DisplayRepresentation] {
    [.play: "Play", .pause: "Pause", .next: "Next", .favorites: "Play favorites"]
  }
}
struct MusicIntent: AppIntent {
  static var title: LocalizedStringResource { "Control Car Studio audio" }
  @Parameter(title: "Action") var action: Transport
  @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
    let audio = Audio.shared
    switch action {
    case .play: audio.resume()
    case .pause: audio.pause()
    case .next: audio.next(1)
    case .favorites:
      let list = audio.tracks.filter(\.favorite)
      guard let first = list.first else { return .result(dialog: "No favorites saved.") }
      audio.play(first, in: list)
    }
    return .result(dialog: "Audio command sent.")
  }
}
struct DestinationIntent: AppIntent {
  static var title: LocalizedStringResource { "Navigate to a saved place" }
  static var openAppWhenRun: Bool { true }
  @Parameter(title: "Place name") var name: String
  @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
    guard
      let entry = Library.shared.all("place").first(where: {
        $0.title.localizedCaseInsensitiveCompare(name) == .orderedSame
      }),
      let p = Place(entry)
    else { return .result(dialog: "Save that place in Car Studio first.") }
    Drive.shared.lock()
    Routes().go(p)
    return .result(dialog: "Opening directions.")
  }
}
struct StudioShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: DriveIntent(), phrases: ["Start driving with \(.applicationName)"],
      shortTitle: "Driving mode", systemImageName: "steeringwheel")
    AppShortcut(
      intent: MusicIntent(), phrases: ["Control music in \(.applicationName)"],
      shortTitle: "Control audio", systemImageName: "music.note")
    AppShortcut(
      intent: DestinationIntent(), phrases: ["Get directions with \(.applicationName)"],
      shortTitle: "Directions", systemImageName: "map")
  }
}
