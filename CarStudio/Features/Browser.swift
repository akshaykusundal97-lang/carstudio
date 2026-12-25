import SwiftUI
@preconcurrency import WebKit

@MainActor
final class Tab: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, Identifiable {
  let browser: WKWebView
  let secret: Bool
  @Published var address = ""
  @Published var title = "New tab"
  @Published var home = true
  @Published var error = ""
  @Published var progress = 0.0
  private var observation: NSKeyValueObservation?
  init(privateMode: Bool = false) {
    let config = WKWebViewConfiguration()
    if privateMode { config.websiteDataStore = .nonPersistent() }
    config.allowsPictureInPictureMediaPlayback = false
    config.allowsAirPlayForMediaPlayback = false
    config.mediaTypesRequiringUserActionForPlayback = .all
    config.allowsInlineMediaPlayback = true
    browser = WKWebView(frame: .zero, configuration: config)
    secret = privateMode
    super.init()
    browser.navigationDelegate = self
    browser.uiDelegate = self
    browser.allowsBackForwardNavigationGestures = true
    observation = browser.observe(\.estimatedProgress, options: .new) { [weak self] _, _ in
      Task { @MainActor in if let self { self.progress = self.browser.estimatedProgress } }
    }
  }
  func open(_ value: String) {
    guard
      let url = Input.address(
        value, engine: UserDefaults.standard.string(forKey: "engine") ?? "Google")
    else {
      error = "Enter a search or HTTPS address."
      return
    }
    address = url.absoluteString
    home = false
    error = ""
    browser.setAllMediaPlaybackSuspended(false, completionHandler: nil)
    browser.load(URLRequest(url: url))
  }
  func suspend() {
    browser.pauseAllMediaPlayback(completionHandler: nil)
    browser.setAllMediaPlaybackSuspended(true, completionHandler: nil)
  }
  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    guard let url = webView.url, url.scheme == "https" else { return }
    title = webView.title ?? url.host ?? "Page"
    address = url.absoluteString
    error = ""
    if !secret { Library.shared.add("history", title, address) }
  }
  func webView(
    _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
  ) {
    let scheme = navigationAction.request.url?.scheme
    if navigationAction.targetFrame?.isMainFrame != false && scheme != "https" {
      error = "Only HTTPS pages can open here."
      decisionHandler(.cancel)
    } else {
      decisionHandler(.allow)
    }
  }
  func webView(
    _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
    for action: WKNavigationAction, windowFeatures: WKWindowFeatures
  ) -> WKWebView? {
    if let url = action.request.url, url.scheme == "https" { open(url.absoluteString) }
    return nil
  }
  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError err: Error
  ) {
    if (err as NSError).code != NSURLErrorCancelled { error = err.localizedDescription }
  }
  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError err: Error) {
    if (err as NSError).code != NSURLErrorCancelled { error = err.localizedDescription }
  }
}
@MainActor final class Browser: ObservableObject {
  @Published var tabs = [Tab()]
  @Published var index = 0
  var tab: Tab { tabs[index] }
  static let defaults = [
    "Google|www.google.com", "YouTube|www.youtube.com", "YT Music|music.youtube.com",
    "Wikipedia|en.wikipedia.org", "Maps|maps.google.com", "Weather|weather.com",
  ]
  @Published var pins = UserDefaults.standard.stringArray(forKey: "pins") ?? Browser.defaults {
    didSet { UserDefaults.standard.set(pins, forKey: "pins") }
  }
  func select(_ i: Int) {
    tab.suspend()
    index = i
    tab.browser.setAllMediaPlaybackSuspended(false, completionHandler: nil)
  }
  func new(_ secret: Bool) {
    tabs.append(Tab(privateMode: secret))
    select(tabs.count - 1)
  }
  func close(_ i: Int) {
    tabs[i].suspend()
    tabs[i].browser.stopLoading()
    tabs.remove(at: i)
    if tabs.isEmpty { tabs = [Tab()] }
    index = 0
    select(0)
  }
  func erase() {
    tabs.forEach {
      $0.suspend()
      $0.browser.stopLoading()
    }
    index = 0
    tabs = [Tab()]
    Library.shared.clear("history")
    WKWebsiteDataStore.default().removeData(
      ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast,
      completionHandler: {})
  }
}
struct WebSurface: UIViewRepresentable {
  let web: WKWebView
  func makeUIView(context: Context) -> WKWebView { web }
  func updateUIView(_ uiView: WKWebView, context: Context) {}
  static func dismantleUIView(_ view: WKWebView, coordinator: ()) {
    view.pauseAllMediaPlayback(completionHandler: nil)
  }
}
struct WebCard: View {
  @ObservedObject var tab: Tab
  @EnvironmentObject var model: Browser
  @EnvironmentObject var drive: Drive
  @EnvironmentObject var store: Library
  @State private var address = ""
  @FocusState private var editing: Bool
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        Button {
          drive.screen = .browser
        } label: {
          Glyph(tab.secret ? "theatermasks.fill" : "square.on.square", "Tabs and bookmarks")
        }
        TextField("Search or URL", text: $address).textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .keyboardType(.webSearch).submitLabel(.go).focused($editing)
          .onSubmit { tab.open(address) }.font(.subheadline)
        Menu {
          Button("Home", systemImage: "house") {
            tab.suspend()
            tab.home = true
            tab.error = ""
            address = ""
          }
          Button("Back", systemImage: "chevron.left") { tab.browser.goBack() }.disabled(
            !tab.browser.canGoBack)
          Button("Forward", systemImage: "chevron.right") { tab.browser.goForward() }.disabled(
            !tab.browser.canGoForward)
          Button(tab.browser.isLoading ? "Stop" : "Reload") {
            if tab.browser.isLoading { tab.browser.stopLoading() } else { tab.browser.reload() }
          }
          Button("Request desktop site") {
            tab.browser.customUserAgent =
              "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Version/17.0 Safari/605.1.15"
            tab.browser.reload()
          }
          if let url = tab.browser.url, !tab.home {
            Button("Bookmark") { store.add("bookmark", tab.title, url.absoluteString) }.disabled(
              tab.secret)
            Button("Pin to home") {
              model.pins.append((url.host ?? "Site") + "|" + url.absoluteString)
            }.disabled(tab.secret)
            ShareLink(item: url)
            Link("Open externally", destination: url)
          }
        } label: {
          Glyph("ellipsis.circle", "Browser controls")
        }
        Expand(.web)
      }.padding(.horizontal, 4).background(.primary.opacity(0.05))
      if tab.progress > 0 && tab.progress < 1 { ProgressView(value: tab.progress) }
      if !tab.error.isEmpty {
        ScrollView {
          Text(tab.error).font(.caption)
          Button("Retry") { tab.open(address) }
        }.padding(5)
      } else if tab.home {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 14) {
            ForEach(model.pins.indices, id: \.self) { i in
              let parts = model.pins[i].components(separatedBy: "|")
              Button {
                tab.open(parts.last ?? "")
              } label: {
                VStack(spacing: 5) {
                  Image(
                    systemName: [
                      "globe", "play.rectangle.fill", "music.note", "book.fill", "map.fill",
                      "cloud.sun.fill",
                    ][i % 6]
                  )
                  .font(.system(size: 17, weight: .semibold)).frame(width: 38, height: 38)
                  .foregroundStyle([Color.cyan, .red, .pink, .primary, .green, .orange][i % 6])
                  .background(.primary.opacity(0.08), in: Circle())
                  Text(parts.first ?? "").font(.caption2).lineLimit(1).frame(maxWidth: 72)
                }.frame(minWidth: 46, minHeight: 48)
              }.buttonStyle(.plain)
            }
          }.padding(.horizontal, 14).frame(maxHeight: .infinity)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        WebSurface(web: tab.browser).id(ObjectIdentifier(tab)).frame(maxHeight: .infinity)
      }
    }.onAppear {
      address = tab.home ? "" : tab.address
      if !tab.home { tab.browser.setAllMediaPlaybackSuspended(false, completionHandler: nil) }
    }.onChange(of: tab.address) { _, v in if !editing { address = v } }
      .onDisappear { tab.suspend() }
  }
}
struct BrowserList: View {
  @EnvironmentObject var browser: Browser
  @EnvironmentObject var drive: Drive
  @EnvironmentObject var store: Library
  @AppStorage("engine") var engine = "Google"
  var body: some View {
    List {
      Section("Tabs") {
        ForEach(browser.tabs.indices, id: \.self) { i in
          Button((browser.tabs[i].secret ? "Private · " : "") + browser.tabs[i].title) {
            browser.select(i)
            drive.screen = nil
          }
        }.onDelete { set in for i in set.sorted(by: >) { browser.close(i) } }
        Button("New tab") {
          browser.new(false)
          drive.screen = nil
        }
        Button("New private tab") {
          browser.new(true)
          drive.screen = nil
        }
      }
      Picker("Search engine", selection: $engine) {
        Text("Google").tag("Google")
        Text("DuckDuckGo").tag("DuckDuckGo")
      }
      Section("Home shortcuts") {
        ForEach(browser.pins.indices, id: \.self) { i in
          Text(browser.pins[i].components(separatedBy: "|").first ?? "")
        }
        .onMove { browser.pins.move(fromOffsets: $0, toOffset: $1) }.onDelete {
          browser.pins.remove(atOffsets: $0)
        }
        EditButton()
        Button("Restore shortcuts") { browser.pins = Browser.defaults }
      }
      ForEach(["bookmark", "history"], id: \.self) { kind in
        Section(kind == "history" ? "History" : "Bookmarks") {
          ForEach(store.all(kind)) { row in
            Button(row.title) {
              browser.tab.open(row.value)
              drive.screen = nil
            }
            .swipeActions { Button("Delete", role: .destructive) { store.remove(row) } }
          }
        }
      }
      Button("Clear history, tabs and site data", role: .destructive) { browser.erase() }
    }.navigationTitle("Browser")
  }
}
