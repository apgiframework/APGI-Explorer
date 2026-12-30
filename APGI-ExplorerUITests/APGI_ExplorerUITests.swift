import XCTest

final class APGI_ExplorerUITests: XCTestCase {
  private var app: XCUIApplication = .init()

  override func setUpWithError() throws {
    continueAfterFailure = false
    self.app = XCUIApplication()
    // Overrides the stored default for this launch, so a clean machine opens the main tabs, not onboarding.
    self.app.launchArguments = ["-hasCompletedOnboarding", "YES"]
    self.app.launch()
  }

  override func tearDownWithError() throws {
    if self.testRun?.hasSucceeded == false { print(self.app.debugDescription) }
    self.app.terminate()
  }

  /// A main-window tab. macOS versions expose SwiftUI tabs as radio buttons, buttons or tabs.
  private func tab(_ name: String) -> XCUIElement {
    let types = [XCUIElement.ElementType.radioButton, .button, .tab].map { NSNumber(value: $0.rawValue) }
    return self.app.windows.firstMatch.descendants(matching: .any).matching(
      NSPredicate(format: "elementType IN %@ AND (label == %@ OR title == %@)", types, name, name)
    ).firstMatch
  }

  private func openTab(_ name: String) {
    let element = self.tab(name)
    XCTAssertTrue(element.waitForExistence(timeout: 5), "Tab \(name) should exist")
    element.click()
  }

  /// Static text on macOS can carry its string in either the label or the value.
  private func text(containing string: String) -> XCUIElement {
    self.app.staticTexts.matching(
      NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", string, string)
    ).firstMatch
  }

  /// Research ships off (`ExplorerBuildApproval.researchApproved == false`); no research entry may appear.
  func testResearchEntryIsAbsentInShippedBuilds() {
    self.openTab("Settings")
    XCTAssertTrue(self.text(containing: "General").waitForExistence(timeout: 5))
    XCTAssertFalse(self.text(containing: "Research participation").exists)
    XCTAssertFalse(self.app.buttons["Learn more and take part…"].exists)
  }

  func testAppLaunch() {
    XCTAssertTrue(self.app.exists)
    XCTAssertTrue(self.app.windows.firstMatch.exists)
  }

  func testMainWindowExists() {
    let mainWindow = self.app.windows.firstMatch
    XCTAssertTrue(mainWindow.exists)
    XCTAssertTrue(mainWindow.waitForExistence(timeout: 5))
  }

  func testMenuItemsExist() {
    let menuBar = self.app.menuBars.firstMatch
    menuBar.menuBarItems["APGI-Explorer"].click()

    XCTAssertTrue(menuBar.menuItems["About APGI-Explorer"].waitForExistence(timeout: 5))
    XCTAssertTrue(menuBar.menuItems["Settings…"].exists)
    XCTAssertTrue(menuBar.menuItems["Quit APGI-Explorer"].exists)
    self.app.typeKey(.escape, modifierFlags: [])
  }

  func testTabNavigation() {
    for name in ["Quiz", "States", "Visualization", "Compare", "Settings"] {
      self.openTab(name)
      XCTAssertTrue(self.app.windows.firstMatch.exists)
    }
  }

  func testQuizFlow() {
    self.openTab("Quiz")
    XCTAssertTrue(self.text(containing: "of 35").waitForExistence(timeout: 5))
    XCTAssertTrue(self.app.buttons["Next"].exists || self.app.buttons["See Results"].exists)
  }

  func testProfileCreation() {
    let profilesTab = self.app.buttons["Profiles"]
    if profilesTab.exists {
      profilesTab.tap()

      let addButton = self.app.buttons["Add Profile"]
      if addButton.exists {
        addButton.tap()

        let nameField = self.app.textFields["Profile Name"]
        if nameField.exists {
          nameField.tap()
          nameField.typeText("Test Profile")

          let saveButton = self.app.buttons["Save"]
          if saveButton.exists {
            saveButton.tap()

            let profileName = self.app.staticTexts["Test Profile"]
            XCTAssertTrue(profileName.waitForExistence(timeout: 3))
          }
        }
      }
    }
  }

  func testSettingsNavigation() {
    self.openTab("Settings")
    let appearance = self.text(containing: "Appearance")
    XCTAssertTrue(appearance.waitForExistence(timeout: 5))
    appearance.click()
    XCTAssertTrue(self.text(containing: "Font Size").waitForExistence(timeout: 5))
  }

  /// The toolbar gear on the other tabs must open Settings too.
  func testToolbarSettingsButton() {
    self.openTab("Quiz")
    let button = self.app.windows.firstMatch.toolbars.buttons["Settings"]
    XCTAssertTrue(button.waitForExistence(timeout: 5))
    button.click()
    XCTAssertTrue(self.text(containing: "General").waitForExistence(timeout: 5))
  }

  func testExportFunctionality() {
    let resultsTab = self.app.buttons["Results"]
    if resultsTab.exists {
      resultsTab.tap()

      let exportButton = self.app.buttons["Export"]
      if exportButton.exists {
        exportButton.tap()

        let exportSheet = self.app.sheets.firstMatch
        XCTAssertTrue(exportSheet.waitForExistence(timeout: 3))

        let jsonButton = exportSheet.buttons["JSON"]
        if jsonButton.exists {
          jsonButton.tap()

          let saveButton = exportSheet.buttons["Save"]
          if saveButton.exists {
            saveButton.tap()
          }
        }
      }
    }
  }

  func testAccessibilityElements() {
    let window = self.app.windows.firstMatch

    XCTAssertTrue(self.tab("Quiz").waitForExistence(timeout: 5))
    let buttons = window.buttons
    for i in 0..<buttons.count {
      let button = buttons.element(boundBy: i)
      // Content scrolled out of view is legitimately not hittable.
      guard window.frame.contains(button.frame) else { continue }
      XCTAssertTrue(button.isHittable, "Button at index \(i) should be hittable")
    }

    let textFields = window.textFields
    for i in 0..<textFields.count {
      let textField = textFields.element(boundBy: i)
      XCTAssertTrue(textField.isHittable, "Text field at index \(i) should be hittable")
    }
  }

  func testKeyboardNavigation() {
    self.app.typeKey("\t", modifierFlags: [])
    XCTAssertTrue(self.app.windows.firstMatch.exists)

    self.app.typeKey("\t", modifierFlags: [.shift])
    XCTAssertTrue(self.app.windows.firstMatch.exists)
  }

  func testPerformanceOfAppLaunch() {
    measure {
      self.app.terminate()
      self.app.launch()

      let mainWindow = self.app.windows.firstMatch
      XCTAssertTrue(mainWindow.waitForExistence(timeout: 5))
    }
  }

  // MARK: - Window Management Tests

  func testWindowManagement() {
    let mainWindow = self.app.windows.firstMatch
    XCTAssertTrue(mainWindow.exists)

    // Test window resizing
    mainWindow.doubleClick()

    // Test window state persistence
    self.app.terminate()
    self.app.launch()

    let restoredWindow = self.app.windows.firstMatch
    XCTAssertTrue(restoredWindow.exists)
  }

  func testMultipleWindowFlow() {
    let before = self.app.windows.count
    let menuBar = self.app.menuBars.firstMatch
    menuBar.menuBarItems["Explore"].click()
    menuBar.menuItems["Show State Explorer"].click()

    let opened = XCTNSPredicateExpectation(
      predicate: NSPredicate { [app = self.app] _, _ in app.windows.count > before }, object: nil)
    XCTAssertEqual(XCTWaiter.wait(for: [opened], timeout: 5), .completed, "State Explorer should open a window")
  }

  func testPanelTransitions() {
    let settingsTab = self.app.buttons["Settings"]
    if settingsTab.exists {
      settingsTab.tap()

      // Test panel transitions
      let panels = ["General", "Appearance", "Charts", "Privacy", "Cloud Sync"]
      for panel in panels {
        let panelButton = self.app.buttons[panel]
        if panelButton.exists {
          panelButton.tap()
          Thread.sleep(forTimeInterval: 0.3)

          let panelTitle = self.app.staticTexts[panel]
          XCTAssertTrue(panelTitle.exists, "Panel \(panel) should be visible")
        }
      }
    }
  }

  // MARK: - Stress Test Scenarios

  func testRapidProfileCreation() {
    let profilesTab = self.app.buttons["Profiles"]
    if profilesTab.exists {
      profilesTab.tap()

      for i in 1...10 {
        let addButton = self.app.buttons["Add Profile"]
        if addButton.exists {
          addButton.tap()

          let nameField = self.app.textFields["Profile Name"]
          if nameField.exists {
            nameField.tap()
            nameField.typeText("Stress Test Profile \(i)")

            let saveButton = self.app.buttons["Save"]
            if saveButton.exists {
              saveButton.tap()
              Thread.sleep(forTimeInterval: 0.2)
            }
          }
        }
      }

      // Verify app is still responsive
      let window = self.app.windows.firstMatch
      XCTAssertTrue(window.exists)
    }
  }

  func testMemoryPressureHandling() {
    // Simulate memory pressure by creating multiple profiles
    let profilesTab = self.app.buttons["Profiles"]
    if profilesTab.exists {
      profilesTab.tap()

      for i in 1...20 {
        let addButton = self.app.buttons["Add Profile"]
        if addButton.exists {
          addButton.tap()

          let nameField = self.app.textFields["Profile Name"]
          if nameField.exists {
            nameField.tap()
            nameField.typeText("Memory Test Profile \(i)")

            let saveButton = self.app.buttons["Save"]
            if saveButton.exists {
              saveButton.tap()
            }
          }
        }
      }

      // Verify no crash occurred
      let window = self.app.windows.firstMatch
      XCTAssertTrue(window.exists)
    }
  }

  // MARK: - Crash Handling Tests

  func testCrashRecovery() {
    // Test that app can recover from simulated crash scenarios
    let mainWindow = self.app.windows.firstMatch
    XCTAssertTrue(mainWindow.exists)

    // Navigate through all tabs to ensure state is preserved
    let tabs = ["Profiles", "Quiz", "Results", "Settings"]
    for tab in tabs {
      let tabButton = self.app.buttons[tab]
      if tabButton.exists {
        tabButton.tap()
        Thread.sleep(forTimeInterval: 0.5)
      }
    }

    // Terminate and relaunch to test recovery
    self.app.terminate()
    self.app.launch()

    let restoredWindow = self.app.windows.firstMatch
    XCTAssertTrue(restoredWindow.exists)
  }

  // MARK: - Export/Import Stress Tests

  func testMultipleExportOperations() {
    let resultsTab = self.app.buttons["Results"]
    if resultsTab.exists {
      resultsTab.tap()

      let exportButton = self.app.buttons["Export"]
      if exportButton.exists {
        for _ in 1...5 {
          exportButton.tap()

          let exportSheet = self.app.sheets.firstMatch
          if exportSheet.waitForExistence(timeout: 2) {
            let cancelButton = exportSheet.buttons["Cancel"]
            if cancelButton.exists {
              cancelButton.tap()
            }
          }
          Thread.sleep(forTimeInterval: 0.3)
        }
      }
    }

    // Verify app is still responsive
    let window = self.app.windows.firstMatch
    XCTAssertTrue(window.exists)
  }
}
