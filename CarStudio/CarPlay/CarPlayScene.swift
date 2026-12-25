import CarPlay
import Combine
import UIKit

// The scene is registered only in the approved audio configuration.
@MainActor final class CarPlayScene: UIResponder, CPTemplateApplicationSceneDelegate {
  private var interface: CPInterfaceController?
  private var list: CPListTemplate?
  private var updates: AnyCancellable?
  private let audio = Audio.shared
  private let store = Library.shared

  func templateApplicationScene(
    _ scene: CPTemplateApplicationScene, didConnect controller: CPInterfaceController
  ) {
    Drive.shared.connect(true)
    interface = controller
    let template = CPListTemplate(title: "Car Studio", sections: sections())
    template.emptyViewTitleVariants = ["No audio yet"]
    template.emptyViewSubtitleVariants = ["Import files on your iPhone when parked."]
    list = template
    controller.setRootTemplate(template, animated: false, completion: nil)
    updates = store.objectWillChange.debounce(for: .milliseconds(350), scheduler: RunLoop.main).sink
    { [weak self] _ in
      Task { @MainActor in
        guard let self else { return }
        self.list?.updateSections(self.sections())
      }
    }
  }
  func templateApplicationScene(
    _ scene: CPTemplateApplicationScene,
    didDisconnectInterfaceController controller: CPInterfaceController
  ) {
    updates = nil
    interface = nil
    list = nil
    Drive.shared.connect(false)
  }
  private func sections() -> [CPListSection] {
    let tracks = audio.tracks
    let recent = store.all("played").compactMap { row in tracks.first { $0.value == row.value } }
    var groups = [
      ("Favorites", tracks.filter(\.favorite)), ("Recently played", Array(recent.prefix(5))),
      ("Library", tracks),
    ]
    for name in Set(tracks.map(\.extra)).sorted() where !name.isEmpty {
      groups.append((name, tracks.filter { $0.extra == name }))
    }
    var remaining = CPListTemplate.maximumItemCount
    var result = [CPListSection]()
    for (name, items) in groups where !items.isEmpty && remaining > 0 {
      guard result.count < CPListTemplate.maximumSectionCount else { break }
      let rows = items.prefix(min(remaining, 30)).map { item in
        let row = CPListItem(text: item.title, detailText: item.extra.isEmpty ? nil : item.extra)
        row.handler = { [weak self] _, done in
          defer { done() }
          guard let self, self.audio.tracks.contains(where: { $0 === item }) else { return }
          self.audio.play(item, in: items)
          self.interface?.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)
        }
        return row
      }
      remaining -= rows.count
      result.append(CPListSection(items: rows, header: name, sectionIndexTitle: nil))
    }
    return result
  }
}
