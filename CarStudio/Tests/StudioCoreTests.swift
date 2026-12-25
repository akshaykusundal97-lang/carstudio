import Foundation
import XCTest

#if canImport(CarStudio)
  @testable import CarStudio
#endif

final class StudioCoreTests: XCTestCase {
  let t = Date(timeIntervalSince1970: 1000)
  func ready() -> Safety {
    var state = Safety()
    state.motionStationary = true
    state.sample(speed: 0, accuracy: 8, time: t)
    state.sample(speed: 0, accuracy: 8, time: t + 7)
    return state
  }
  func testConfirmation() {
    var s = ready()
    XCTAssertTrue(s.eligible(t + 7))
    XCTAssertFalse(s.parked(t + 7))
    s.confirmed = true
    XCTAssertTrue(s.parked(t + 7))
    XCTAssertFalse(s.parked(t + 21))
    s.connected = true
    XCTAssertFalse(s.parked(t + 7))
    s.connected = false
    s.motionStationary = false
    XCTAssertFalse(s.parked(t + 7))
  }
  func testMovement() {
    var s = ready()
    s.confirmed = true
    s.sample(speed: 1.2, accuracy: 5, time: t + 8)
    XCTAssertFalse(s.parked(t + 8))
    XCTAssertFalse(s.confirmed)
    s.sample(speed: -1, accuracy: 4, time: t + 9)
    XCTAssertNil(s.fixTime)
    s.sample(speed: 0, accuracy: 60, time: t + 10)
    XCTAssertNil(s.fixTime)
  }
  func testStaleFix() {
    var s = ready()
    s.confirmed = true
    s.sample(speed: 0, accuracy: 4, time: t + 50)
    XCTAssertFalse(s.eligible(t + 50))
    XCTAssertFalse(s.eligible(t + 57), "One sample cannot establish a stationary interval")
    XCTAssertFalse(s.confirmed)
  }
  func testSearch() {
    XCTAssertEqual(Input.address("example.org")?.absoluteString, "https://example.org")
    XCTAssertEqual(Input.address("Pune cafes", engine: "DuckDuckGo")?.host, "duckduckgo.com")
    XCTAssertEqual(Input.address("x & y")?.query, "q=x%20%26%20y")
    XCTAssertNil(Input.address("http://example.org"))
    XCTAssertNil(Input.address("file:///tmp/test"))
    XCTAssertNil(Input.address("https://a:b@example.org"))
    XCTAssertNil(Input.address(" "))
  }
  func testVideos() {
    let id = "ABC-efg_123"
    for link in [
      id, "https://youtu.be/" + id, "https://youtube.com/shorts/" + id,
      "https://www.youtube.com/watch?v=" + id + "&t=10",
    ] {
      XCTAssertEqual(Input.videoID(link), id)
    }
    XCTAssertNil(Input.videoID("https://notyoutube.com/watch?v=" + id))
    XCTAssertNil(Input.videoID("https://youtube.com/watch?v=x"))
    XCTAssertNil(Input.videoID("file:///" + id))
  }
  func testLayout() throws {
    for layout in Layout.allCases {
      XCTAssertEqual(Set(layout.panels), Set(Panel.allCases))
      XCTAssertEqual(
        try JSONDecoder().decode(Layout.self, from: JSONEncoder().encode(layout)), layout)
    }
    XCTAssertEqual(Layout.custom.fraction(-0.8), 0.28)
    XCTAssertEqual(Layout.custom.fraction(4), 0.72)
    XCTAssertEqual(Layout.route.fraction(0), 0.7)
  }
  func testAudioQueue() {
    XCTAssertNil(Input.step(0, by: 1, count: 0))
    XCTAssertEqual(Input.step(0, by: -1, count: 3), 2)
    XCTAssertEqual(Input.step(2, by: 1, count: 3), 0)
    XCTAssertEqual(Input.time(69), "1:09")
    XCTAssertEqual(Input.time(.infinity), "–:––")
    XCTAssertEqual(Input.distance(1609.344, miles: true), "1.0 mi")
  }
}
#if os(Linux)
  @main enum Runner {
    static func main() {
      typealias T = StudioCoreTests
      XCTMain([
        testCase([
          ("confirmation", T.testConfirmation), ("movement", T.testMovement),
          ("stale", T.testStaleFix), ("search", T.testSearch), ("video", T.testVideos),
          ("layout", T.testLayout), ("audio", T.testAudioQueue),
        ])
      ])
    }
  }
#endif
