import SwiftData
import SwiftUI
import WidgetKit

@Model final class Entry {
  var kind: String
  var title: String
  var value: String
  var date: Date
  var extra: String
  var favorite: Bool
  init(_ kind: String, _ title: String, _ value: String, extra: String = "") {
    self.kind = kind
    self.title = title
    self.value = value
    self.extra = extra
    self.date = .now
    favorite = false
  }
}

@MainActor final class Library: ObservableObject {
  static let shared = Library()
  private let container: ModelContainer?
  @Published var entries = [Entry]()
  @Published var message: String?
  init() {
    container = try? ModelContainer(for: Entry.self)
    if let context = container?.mainContext {
      do {
        entries = try context.fetch(
          FetchDescriptor<Entry>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
      } catch { message = error.localizedDescription }
    } else {
      message = "Storage unavailable. Changes will last for this session only."
    }
  }
  func all(_ kind: String) -> [Entry] { entries.filter { $0.kind == kind } }
  func save() {
    do { try container?.mainContext.save() } catch { message = error.localizedDescription }
    objectWillChange.send()
  }
  @discardableResult func add(_ kind: String, _ title: String, _ value: String, extra: String = "")
    -> Entry
  {
    let item = entries.first { $0.kind == kind && $0.value == value } ?? Entry(kind, title, value)
    if !entries.contains(where: { $0 === item }) { container?.mainContext.insert(item) }
    entries.removeAll { $0 === item }
    item.title = title
    item.extra = extra
    item.date = .now
    entries.insert(item, at: 0)
    if ["recent", "history", "played", "videoRecent"].contains(kind) {
      for old in all(kind).dropFirst(80) { remove(old) }
    }
    save()
    return item
  }
  func remove(_ item: Entry) {
    entries.removeAll { $0 === item }
    container?.mainContext.delete(item)
    save()
  }
  func clear(_ kind: String? = nil) {
    for item in entries where kind == nil || item.kind == kind { remove(item) }
  }
  func shareTrip(_ summary: String?) {
    #if STUDIO_GROUP
      let group = "group." + (Bundle.main.bundleIdentifier ?? "") + ".shared"
      UserDefaults(suiteName: group)?.set(summary, forKey: "lastTrip")
      WidgetCenter.shared.reloadAllTimelines()
    #endif
  }
}
