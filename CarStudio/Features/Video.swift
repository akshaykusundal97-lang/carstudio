import SwiftUI
import WebKit

struct Clip: Identifiable, Sendable {
  let id: String
  let title: String
  let channel: String
  let thumb: URL?
  let duration: String
}
enum YouTube {
  struct Results: Decodable {
    struct Item: Decodable {
      struct Key: Decodable { let videoId: String }
      struct Snippet: Decodable {
        struct Thumb: Decodable { let url: String }
        let title: String
        let channelTitle: String
        let thumbnails: [String: Thumb]
      }
      let id: Key
      let snippet: Snippet
    }
    let items: [Item]
  }
  struct Lengths: Decodable {
    struct Item: Decodable {
      struct Details: Decodable { let duration: String }
      let id: String
      let contentDetails: Details
    }
    let items: [Item]
  }
  static func get(_ endpoint: String, _ params: [String: String], key: String) async throws -> Data
  {
    var c = URLComponents(string: "https://www.googleapis.com/youtube/v3/" + endpoint)!
    c.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
    var req = URLRequest(url: c.url!)
    req.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
    req.setValue(Bundle.main.bundleIdentifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
    let (data, res) = try await URLSession.shared.data(for: req)
    if let code = (res as? HTTPURLResponse)?.statusCode, code != 200 {
      throw NSError(
        domain: "YouTube", code: code,
        userInfo: [
          NSLocalizedDescriptionKey:
            "YouTube returned \(code). Check network, key restrictions and daily quota."
        ])
    }
    return data
  }
  static func search(_ q: String, key: String) async throws -> [Clip] {
    let data = try await get(
      "search",
      ["part": "snippet", "q": q, "type": "video", "videoEmbeddable": "true", "maxResults": "12"],
      key: key)
    let items = try JSONDecoder().decode(Results.self, from: data).items
    let ids = items.map { $0.id.videoId }.joined(separator: ",")
    var durations = [String: String]()
    if !ids.isEmpty,
      let info = try? await get("videos", ["part": "contentDetails", "id": ids], key: key),
      let rows = try? JSONDecoder().decode(Lengths.self, from: info)
    {
      for row in rows.items {
        durations[row.id] = row.contentDetails.duration.replacingOccurrences(of: "PT", with: "")
          .lowercased()
      }
    }
    return items.map { item in
      let s = item.snippet
      let id = item.id.videoId
      return Clip(
        id: id, title: s.title, channel: s.channelTitle,
        thumb: URL(string: s.thumbnails["medium"]?.url ?? ""), duration: durations[id] ?? "")
    }
  }
}
struct Embed: UIViewRepresentable {
  var id: String
  func makeUIView(context: Context) -> WKWebView {
    let config = WKWebViewConfiguration()
    config.allowsInlineMediaPlayback = true
    config.allowsPictureInPictureMediaPlayback = false
    config.allowsAirPlayForMediaPlayback = false
    config.mediaTypesRequiringUserActionForPlayback = .all
    let web = WKWebView(frame: .zero, configuration: config)
    guard let safe = Input.videoID(id), let bundle = Bundle.main.bundleIdentifier else {
      return web
    }
    var req = URLRequest(
      url: URL(string: "https://www.youtube.com/embed/" + safe + "?playsinline=1")!)
    req.setValue("https://" + bundle + "/", forHTTPHeaderField: "Referer")
    web.load(req)
    return web
  }
  func updateUIView(_ view: WKWebView, context: Context) {}
  static func dismantleUIView(_ view: WKWebView, coordinator: ()) {
    view.pauseAllMediaPlayback(completionHandler: nil)
    view.stopLoading()
    view.loadHTMLString("", baseURL: nil)
  }
}
struct VideoPage: View {
  @EnvironmentObject var store: Library
  @EnvironmentObject var audio: Audio
  @EnvironmentObject var drive: Drive
  @Environment(\.scenePhase) var phase
  @State private var query = ""
  @State private var selection: Clip?
  @State private var clips = [Clip]()
  @State private var error = ""
  @State private var busy = false
  var key: String { Bundle.main.object(forInfoDictionaryKey: "YouTubeKey") as? String ?? "" }
  func select(_ id: String, _ title: String) {
    guard Input.videoID(id) != nil else { return }
    audio.pause()
    selection = Clip(id: id, title: title, channel: "", thumb: nil, duration: "")
    store.add("videoRecent", title, id)
  }
  func search() {
    error = ""
    if let url = URL(string: query), url.scheme == "https", url.host == "music.youtube.com" {
      store.add("musicLink", url.lastPathComponent + " · " + query, query)
      query = ""
      return
    }
    if let id = Input.videoID(query) {
      select(id, "YouTube · " + id)
      return
    }
    guard !key.isEmpty else {
      error =
        "Paste a YouTube link, or use Search on YouTube. In-app text search requires a configured Data API key."
      return
    }
    busy = true
    Task {
      defer { busy = false }
      do {
        clips = try await YouTube.search(query, key: key)
        if clips.isEmpty { error = "No embeddable results." }
      } catch { self.error = error.localizedDescription }
    }
  }
  var external: URL {
    var u = URLComponents(string: "https://www.youtube.com/results")!
    u.queryItems = [URLQueryItem(name: "search_query", value: query)]
    return u.url!
  }
  var body: some View {
    Group {
      if let clip = selection, let url = URL(string: "https://www.youtube.com/watch?v=" + clip.id) {
        GeometryReader { g in
          VStack {
            if phase == .active && drive.parked && g.size.width >= 200 && g.size.height >= 288 {
              Embed(id: clip.id).frame(
                width: g.size.width,
                height: max(200, min(g.size.height - 88, g.size.width * 9 / 16)))
            } else {
              Text("Rotate to portrait or pin the video and expand its panel.")
            }
            Text(clip.title).font(.headline).lineLimit(1)
            HStack {
              Button("Back") { selection = nil }
              Spacer()
              Button("Pin") {
                drive.clipID = clip.id
                drive.screen = nil
              }
              Spacer()
              Button("Save") { store.add("video", clip.title, clip.id) }
              Spacer()
              ShareLink(item: url)
              Spacer()
              Link("YouTube", destination: url)
            }.padding(.horizontal).frame(height: 44)
          }
        }
      } else {
        List {
          Section("YouTube") {
            TextField("Search or paste a video link", text: $query).textInputAutocapitalization(
              .never
            ).onSubmit { search() }
            Button("Open link or search") { search() }.disabled(busy || query.isEmpty)
            if busy { ProgressView() }
            if !error.isEmpty { Text(error).font(.footnote) }
            Link("Search on YouTube", destination: external)
          }
          ForEach(clips) { c in
            Button {
              select(c.id, c.title)
            } label: {
              HStack {
                AsyncImage(url: c.thumb) { image in
                  image.resizable().scaledToFit()
                } placeholder: {
                  ProgressView()
                }.frame(width: 128, height: 74)
                VStack(alignment: .leading) {
                  Text(c.title)
                  Text(c.channel + "  " + c.duration).font(.caption)
                }
              }
            }
          }
          Section("YouTube Music") {
            Link("Open YouTube Music", destination: URL(string: "https://music.youtube.com/")!)
            Text("Paste a music.youtube.com song or playlist URL above to save it.").font(.caption)
            ForEach(store.all("musicLink")) { row in
              if let url = URL(string: row.value) {
                Link(row.title, destination: url).swipeActions {
                  Button("Delete", role: .destructive) { store.remove(row) }
                }
              }
            }
          }
          ForEach(["video", "videoRecent"], id: \.self) { kind in
            Section(kind == "video" ? "Favorites" : "Recently opened") {
              ForEach(store.all(kind)) { e in
                Button(e.title) { select(e.value, e.title) }.swipeActions {
                  Button("Delete", role: .destructive) { store.remove(e) }
                }
              }
            }
          }
        }
      }
    }.navigationTitle("YouTube").onChange(of: phase) { _, p in if p != .active { selection = nil } }
  }
}
