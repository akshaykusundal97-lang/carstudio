import XCTest

final class DashboardTests: XCTestCase {
  @MainActor func testParkedPanelsAndLock() throws {
    #if targetEnvironment(simulator)
      let app = XCUIApplication()
      app.launchArguments += ["-demo"]
      app.launch()
      for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
        XCUIDevice.shared.orientation = orientation
        for id in ["places", "library", "youtube", "drive"] {
          XCTAssertTrue(app.buttons[id].waitForExistence(timeout: 6), id)
        }
      }
      app.buttons["drive"].tap()
      XCTAssertTrue(app.buttons["park"].waitForExistence(timeout: 3))
      XCTAssertFalse(app.buttons["youtube"].exists)
      XCTAssertFalse(app.buttons["places"].exists)
    #else
      throw XCTSkip("The demo is simulator only.")
    #endif
  }
}
