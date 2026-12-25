import SwiftUI
import WidgetKit

struct TripSnapshot: TimelineEntry {
  let date: Date
  let summary: String?
}
struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> TripSnapshot { .init(date: .now, summary: nil) }
  func getSnapshot(in context: Context, completion: @escaping (TripSnapshot) -> Void) {
    completion(read())
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<TripSnapshot>) -> Void) {
    completion(Timeline(entries: [read()], policy: .after(Date().addingTimeInterval(1800))))
  }
  func read() -> TripSnapshot {
    #if STUDIO_GROUP
      let app = String((Bundle.main.bundleIdentifier ?? "").dropLast(".Widget".count))
      let summary = UserDefaults(suiteName: "group." + app + ".shared")?.string(forKey: "lastTrip")
      return .init(date: .now, summary: summary)
    #else
      return .init(date: .now, summary: nil)
    #endif
  }
}
@main struct CarStudioWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "CarStudioTrip", provider: Provider()) { snapshot in
      VStack(alignment: .leading, spacing: 8) {
        Label("Car Studio", systemImage: "location.north.fill").font(.caption.bold())
          .foregroundStyle(.cyan)
        if let summary = snapshot.summary {
          Text("Last trip").font(.caption)
          Text(summary.replacingOccurrences(of: " · ", with: "\n")).font(.title3.bold())
            .minimumScaleFactor(0.65)
        } else {
          Text(snapshot.date, format: .dateTime.weekday(.wide)).font(.headline)
          Text(snapshot.date, format: .dateTime.day().month()).font(.title.bold())
        }
      }.containerBackground(for: .widget) { Color(red: 0.05, green: 0.09, blue: 0.15) }
    }.configurationDisplayName("Car Studio").description(
      "Today or your last saved trip when sharing is enabled."
    ).supportedFamilies([.systemSmall])
  }
}
