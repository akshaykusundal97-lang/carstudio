import MapKit
import XCTest

@testable import CarStudio

final class IntegrationTests: XCTestCase {
  @MainActor func testTabIsolation() {
    let browser = Browser()
    let original = browser.tab
    browser.new(true)
    XCTAssertFalse(browser.tab.browser.configuration.websiteDataStore.isPersistent)
    browser.close(1)
    XCTAssertTrue(original === browser.tab)
  }
  @MainActor func testDestinationStorage() {
    let first = Library()
    let p = Place("Pune", .init(latitude: 18.5204, longitude: 73.8567))
    let token = UUID().uuidString
    let row = first.add(token, p.name, p.key)
    defer { first.remove(row) }
    let second = Library()
    XCTAssertEqual(second.all(token).first.flatMap { Place($0) }?.key, p.key)
  }
  @MainActor func testDisconnectDoesNotUnlock() {
    let drive = Drive.shared
    drive.connect(true)
    XCTAssertFalse(drive.parked)
    drive.connect(false)
    XCTAssertFalse(drive.parked)
    XCTAssertFalse(drive.safety.eligible(.now))
  }
  @MainActor func testMissingGPS() async {
    let routes = Routes()
    await routes.preview(Place("Test", .init(latitude: 0, longitude: 0)), from: nil, demo: false)
    XCTAssertNil(routes.route)
    XCTAssertFalse(routes.issue.isEmpty)
    routes.clear()
    XCTAssertNil(routes.destination)
  }
}
