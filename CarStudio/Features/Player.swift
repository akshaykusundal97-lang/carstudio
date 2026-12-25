import MusicKit
import SwiftUI
import UniformTypeIdentifiers

struct PlayerCard: View {
  @EnvironmentObject var a: Audio
  @EnvironmentObject var d: Drive
  @EnvironmentObject var store: Library
  @Environment(\.scenePhase) private var phase
  var body: some View {
    if let id = d.clipID, d.parked {
      GeometryReader { g in
        VStack(spacing: 0) {
          HStack(spacing: 0) {
            Button {
              d.clipID = nil
            } label: {
              Glyph("xmark", "Remove video")
            }
            Text("YouTube").font(.caption.bold())
            Spacer()
            if let url = URL(string: "https://www.youtube.com/watch?v=" + id) {
              Link(destination: url) { Glyph("arrow.up.right.square", "Open YouTube") }
            }
            Expand(.music)
          }
          if g.size.width >= 200 && g.size.height >= 244 && phase == .active && d.screen == nil {
            Embed(id: id).frame(width: g.size.width, height: g.size.height - 44)
          } else {
            Button("Expand video") { d.expanded = .music }.frame(maxHeight: .infinity)
          }
        }
      }
    } else {
      controls
    }
  }
  var controls: some View {
    GeometryReader { proxy in
      let tall = proxy.size.height > 205
      let wide = proxy.size.width > 310
      VStack(spacing: 0) {
        Spacer(minLength: 0)
        HStack(spacing: 8) {
          if wide || tall {
            Group {
              if let image = a.art {
                Image(uiImage: image).resizable().scaledToFill()
              } else if let cover = a.song?.artwork {
                ArtworkImage(cover, width: 58, height: 58)
              } else {
                Image("Mark").resizable()
              }
            }.frame(width: tall ? 56 : 40, height: tall ? 56 : 40).clipShape(
              RoundedRectangle(cornerRadius: 11))
          }
          VStack(alignment: .leading, spacing: 3) {
            Text(a.title).font(.headline).lineLimit(1)
            Text(
              a.error.isEmpty
                ? (a.current == nil && a.song == nil && d.parked
                  ? "Files, Apple Music & YouTube" : a.subtitle) : a.error
            )
            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
          }.frame(maxWidth: .infinity, alignment: .leading)
          if d.parked {
            if proxy.size.width < 230 {
              Button {
                d.screen = .video
              } label: {
                Glyph("play.rectangle.fill", "YouTube").foregroundStyle(.red)
              }.accessibilityIdentifier("youtube")
            }
            Expand(.music)
          }
        }
        if tall { Spacer(minLength: 3) }
        if a.length > 0 && proxy.size.height > 142 {
          HStack {
            Text(Input.time(a.elapsed))
            Slider(
              value: Binding(get: { min(a.elapsed, a.length) }, set: { a.seek($0) }),
              in: 0...max(1, a.length)
            )
            .accessibilityLabel("Playback position").disabled(!d.parked)
            Text("−" + Input.time(a.length - a.elapsed))
          }.font(.caption2).monospacedDigit()
        }
        HStack(spacing: 0) {
          if d.parked {
            Button {
              d.screen = .library
            } label: {
              Glyph("music.note.list", "Library")
            }.accessibilityIdentifier("library")
          }
          Spacer(minLength: 0)
          Group {
            Button {
              a.next(-1)
            } label: {
              Glyph("backward.fill", "Previous")
            }
            Button {
              a.toggle()
            } label: {
              Glyph(a.playing ? "pause.fill" : "play.fill", a.playing ? "Pause" : "Play")
                .foregroundStyle(.black).background(.tint, in: Circle())
            }
            Button {
              a.next(1)
            } label: {
              Glyph("forward.fill", "Next")
            }
          }.disabled(a.tracks.isEmpty && a.song == nil)
          Spacer(minLength: 0)
          if d.parked && proxy.size.width >= 230 {
            Button {
              d.screen = .video
            } label: {
              Glyph("play.rectangle.fill", "YouTube").foregroundStyle(.red)
            }.accessibilityIdentifier("youtube")
          }
        }
        if tall && d.parked {
          HStack {
            Button {
              a.shuffle.toggle()
            } label: {
              Glyph("shuffle", "Shuffle").opacity(a.shuffle ? 1 : 0.45)
            }
            Button {
              a.looping.toggle()
            } label: {
              Glyph("repeat.1", "Repeat").opacity(a.looping ? 1 : 0.45)
            }
            Button {
              a.current?.favorite.toggle()
              store.save()
            } label: {
              Glyph(a.current?.favorite == true ? "heart.fill" : "heart", "Favorite")
            }.disabled(a.current == nil)
            OutputPicker().frame(width: 44, height: 44)
          }.disabled(a.song != nil)
        }
        if tall && !d.parked && d.started != nil { Text(d.summary).font(.caption).padding(.top, 8) }
        Spacer(minLength: 0)
      }.padding(.horizontal, wide ? 15 : 4)
    }.background(
      LinearGradient(
        colors: [Color.indigo.opacity(0.25), Color.cyan.opacity(0.05)], startPoint: .topLeading,
        endPoint: .bottomTrailing))
  }
}
struct MusicLibrary: View {
  @EnvironmentObject var a: Audio
  @EnvironmentObject var d: Drive
  @EnvironmentObject var store: Library
  @State private var importing = false
  @State private var term = ""
  @State private var stream = ""
  @State private var playlist = ""
  @State private var filter = "All"
  var filters: [String] {
    ["All", "Favorites", "Recently played", "Queue"]
      + Array(Set(a.tracks.map(\.extra).filter { !$0.isEmpty })).sorted()
  }
  var items: [Entry] {
    switch filter {
    case "All": return a.tracks
    case "Queue": return a.queue
    case "Favorites": return a.tracks.filter(\.favorite)
    case "Recently played":
      return store.all("played").compactMap { e in a.tracks.first { $0.value == e.value } }
    default: return a.tracks.filter { $0.extra == filter }
    }
  }
  var body: some View {
    List {
      if !a.error.isEmpty { Text(a.error).foregroundStyle(.red) }
      Section("On this iPhone") {
        Button("Import audio from Files", systemImage: "plus.circle") { importing = true }
        Picker("Show", selection: $filter) { ForEach(filters, id: \.self) { Text($0).tag($0) } }
        TextField("Playlist name to assign", text: $playlist)
        ForEach(items) { e in
          HStack {
            Button(e.title) {
              a.play(e, in: items)
              d.screen = nil
            }
            Spacer()
            Menu {
              Button(e.favorite ? "Unfavorite" : "Favorite") {
                e.favorite.toggle()
                store.save()
              }
              Button("Assign to " + playlist) {
                e.extra = playlist
                store.save()
              }.disabled(playlist.isEmpty || filters.prefix(4).contains(playlist))
              Button("Remove from playlist") {
                e.extra = ""
                store.save()
              }
              Button("Add to queue") { a.queue.append(e) }.disabled(
                a.queue.contains(where: { $0 === e }))
              Button("Remove from queue") { a.queue.removeAll { $0 === e } }
              Button("Delete import", role: .destructive) { a.delete(e) }
            } label: {
              Glyph("ellipsis.circle", "Track actions")
            }
          }.buttonStyle(.borderless)
        }
      }
      Section("Authorized radio stream") {
        TextField("HTTPS audio stream URL", text: $stream).textInputAutocapitalization(.never)
          .keyboardType(.URL)
        Button("Save stream") {
          if let url = URL(string: stream), url.scheme == "https", let host = url.host {
            store.add("track", host, stream)
            stream = ""
            filter = "All"
          } else {
            a.error = "Use an HTTPS stream URL."
          }
        }
      }
      Section("Apple Music") {
        Link("Open Apple Music", destination: URL(string: "https://music.apple.com/")!)
        TextField("Artist or song", text: $term).onSubmit { Task { await a.searchApple(term) } }
        Button("Search catalog") { Task { await a.searchApple(term) } }.disabled(term.isEmpty)
        ForEach(a.catalog.indices, id: \.self) { n in
          Button(a.catalog[n].title + " · " + a.catalog[n].artistName) {
            a.playApple(a.catalog, at: n)
            d.screen = nil
          }
        }
      }
      NavigationLink("YouTube & YouTube Music") { VideoPage() }
      OutputPicker().frame(height: 44)
    }.navigationTitle("Music")
      .fileImporter(
        isPresented: $importing, allowedContentTypes: [.audio], allowsMultipleSelection: true
      ) { result in
        switch result {
        case .success(let urls): Task { await a.importFiles(urls) }
        case .failure(let error): a.error = error.localizedDescription
        }
      }
  }
}
