@preconcurrency import AVFoundation
import AVKit
@preconcurrency import MediaPlayer
import MusicKit
import SwiftUI

struct OutputPicker: UIViewRepresentable {
  func makeUIView(context: Context) -> AVRoutePickerView { AVRoutePickerView() }
  func updateUIView(_ view: AVRoutePickerView, context: Context) { view.tintColor = .label }
}
@MainActor final class Audio: NSObject, ObservableObject {
  static let shared = Audio()
  private let player = AVPlayer()
  private let session = AVAudioSession.sharedInstance()
  private let store = Library.shared
  private var observer: Any?
  private var interrupted = false
  @Published var current: Entry?
  @Published var playing = false
  @Published var elapsed = 0.0
  @Published var length = 0.0
  @Published var queue = [Entry]()
  @Published var shuffle = false
  @Published var looping = false
  @Published var error = ""
  @Published var art: UIImage?
  @Published var artist = ""
  @Published var catalog = [Song]()
  @Published var apple = [Song]()
  @Published var index = 0
  var song: Song? { apple.indices.contains(index) ? apple[index] : nil }
  var title: String { song?.title ?? current?.title ?? "Your music" }
  var subtitle: String {
    song?.artistName
      ?? (artist.isEmpty ? (current == nil ? "Choose audio while parked" : "Car Studio") : artist)
  }
  var tracks: [Entry] { store.all("track") }
  var folder: URL {
    URL.documentsDirectory.appending(path: "StudioAudio", directoryHint: .isDirectory)
  }
  var engine: ApplicationMusicPlayer { ApplicationMusicPlayer.shared }
  override init() {
    super.init()
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(end(_:)), name: AVPlayerItem.didPlayToEndTimeNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(interrupt(_:)), name: AVAudioSession.interruptionNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(change(_:)), name: AVAudioSession.routeChangeNotification,
      object: nil)
    observer = player.addPeriodicTimeObserver(
      forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
    ) { [weak self] _ in
      Task { @MainActor in self?.sync() }
    }
    let commands = MPRemoteCommandCenter.shared()
    bind(commands.playCommand) { $0.resume() }
    bind(commands.pauseCommand) { $0.pause() }
    bind(commands.togglePlayPauseCommand) { $0.toggle() }
    bind(commands.nextTrackCommand) { $0.next(1) }
    bind(commands.previousTrackCommand) { $0.next(-1) }
  }
  private func bind(
    _ command: MPRemoteCommand, _ action: @escaping @MainActor @Sendable (Audio) -> Void
  ) {
    command.isEnabled = true
    command.addTarget { [weak self] _ in
      Task { @MainActor in if let self { action(self) } }
      return .success
    }
  }
  @objc private func end(_ note: Notification) {
    guard let item = note.object as? AVPlayerItem, item === player.currentItem else { return }
    if looping {
      seek(0)
      resume()
    } else {
      next(1)
    }
  }
  @objc private func interrupt(_ note: Notification) {
    if (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
      == AVAudioSession.InterruptionType.began.rawValue
    {
      interrupted = playing
      pause()
    } else if interrupted, let flags = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
      AVAudioSession.InterruptionOptions(rawValue: flags).contains(.shouldResume)
    {
      interrupted = false
      resume()
    }
  }
  @objc private func change(_ note: Notification) {
    if (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
      == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
    {
      interrupted = false
      pause()
    }
  }
  func importFiles(_ urls: [URL]) async {
    for url in urls {
      let allowed = url.startAccessingSecurityScopedResource()
      defer { if allowed { url.stopAccessingSecurityScopedResource() } }
      let filename = UUID().uuidString + "." + url.pathExtension
      let destination = folder.appending(path: filename)
      do {
        try await Task.detached {
          try FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
          try FileManager.default.copyItem(at: url, to: destination)
        }.value
        store.add("track", url.deletingPathExtension().lastPathComponent, filename)
      } catch { self.error = error.localizedDescription }
    }
  }
  func delete(_ item: Entry) {
    if current === item { stop() }
    if !item.value.hasPrefix("https://") {
      try? FileManager.default.removeItem(at: folder.appending(path: item.value))
    }
    queue.removeAll { $0 === item }
    for ref in store.all("played") where ref.value == item.value { store.remove(ref) }
    store.remove(item)
  }
  func play(_ item: Entry, in list: [Entry]? = nil) {
    stop()
    queue = list ?? tracks
    current = item
    error = ""
    let url =
      item.value.hasPrefix("https://")
      ? URL(string: item.value) : folder.appending(path: item.value)
    guard let url else {
      error = "Invalid audio link"
      return
    }
    let asset = AVURLAsset(url: url)
    player.replaceCurrentItem(with: AVPlayerItem(asset: asset))
    store.add("played", item.title, item.value)
    resume()
    guard url.isFileURL else { return }
    Task {
      let metadata = try? await asset.load(.commonMetadata)
      for field in metadata ?? [] {
        if field.commonKey == .commonKeyArtist, let name = try? await field.load(.stringValue),
          current === item
        {
          artist = name
        }
        if field.commonKey == .commonKeyArtwork, let data = try? await field.load(.dataValue),
          current === item
        {
          art = UIImage(data: data)
        }
      }
      publish()
    }
  }
  func sync() {
    if let song {
      length = song.duration ?? 0
      elapsed = max(0, engine.playbackTime)
      playing = engine.state.playbackStatus == .playing
      return
    }
    guard current != nil else { return }
    if let item = player.currentItem, item.status == .failed {
      error = item.error?.localizedDescription ?? "Cannot play this file."
      playing = false
      return
    }
    let duration = player.currentItem?.duration.seconds ?? 0
    length = duration.isFinite ? duration : 0
    let t = player.currentTime().seconds
    elapsed = t.isFinite ? max(0, t) : 0
    playing = player.timeControlStatus != .paused
  }
  func publish() {
    guard let current else { return }
    var fields: [String: Any] = [
      MPMediaItemPropertyTitle: current.title, MPMediaItemPropertyArtist: subtitle,
      MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
    if length > 0 { fields[MPMediaItemPropertyPlaybackDuration] = length }
    if let art {
      fields[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: art.size) { _ in art }
    }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = fields
  }
  func stop() {
    player.pause()
    player.replaceCurrentItem(with: nil)
    if song != nil { engine.stop() }
    current = nil
    apple = []
    queue = []
    art = nil
    artist = ""
    playing = false
    elapsed = 0
    length = 0
    interrupted = false
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
  }
  func toggle() { if playing { pause() } else { resume() } }
  func resume() {
    if song != nil {
      Task {
        do {
          try await engine.play()
          sync()
        } catch { self.error = error.localizedDescription }
      }
      return
    }
    guard current != nil else {
      if let first = tracks.first { play(first) }
      return
    }
    do {
      try session.setCategory(.playback, mode: .default)
      try session.setActive(true)
      player.play()
      playing = true
      publish()
    } catch { self.error = error.localizedDescription }
  }
  func pause() {
    if song != nil { engine.pause() } else { player.pause() }
    playing = false
    publish()
  }
  func seek(_ t: Double) {
    if song != nil {
      engine.playbackTime = t
    } else {
      player.seek(to: CMTime(seconds: t, preferredTimescale: 600))
    }
    elapsed = t
    publish()
  }
  func next(_ delta: Int) {
    if song != nil, let next = Input.step(index, by: delta, count: apple.count) {
      playApple(apple, at: next)
      return
    }
    let items = queue.isEmpty ? tracks : queue
    let pos = items.firstIndex { $0 === current } ?? -1
    guard let n = Input.step(pos, by: delta, count: items.count) else { return }
    play(items[shuffle ? Int.random(in: 0..<items.count) : n], in: items)
  }
  func searchApple(_ text: String) async {
    #if STUDIO_MUSIC
      guard await MusicAuthorization.request() == .authorized else {
        error = "Allow Apple Music in Settings."
        return
      }
      do {
        var request = MusicCatalogSearchRequest(term: text, types: [Song.self])
        request.limit = 20
        let response = try await request.response()
        catalog = Array(response.songs)
        error = catalog.isEmpty ? "No songs found." : ""
      } catch { self.error = error.localizedDescription }
    #else
      error = "Catalog search needs MusicKit enabled in Xcode. You can open Apple Music directly."
    #endif
  }
  func playApple(_ songs: [Song], at position: Int) {
    guard songs.indices.contains(position) else { return }
    stop()
    apple = songs
    index = position
    engine.queue = ApplicationMusicPlayer.Queue(for: [songs[position]])
    resume()
  }
}
