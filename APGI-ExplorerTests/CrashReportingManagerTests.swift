import XCTest

@testable import APGI_Explorer

@MainActor
final class CrashReportingManagerTests: XCTestCase {
  private let suite = "ExplorerTests.\(UUID().uuidString)"
  private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  private var reports: URL { root.appendingPathComponent("CrashReports", isDirectory: true) }

  private func makeManager() throws -> CrashReportingManager {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    return CrashReportingManager(defaults: defaults, documentsDirectory: root)
  }

  override func tearDownWithError() throws {
    UserDefaults.standard.removePersistentDomain(forName: suite)
    if FileManager.default.fileExists(atPath: root.path) {
      try FileManager.default.removeItem(at: root)
    }
  }

  func testConsentPersistsAndControlsReportCreation() throws {
    let manager = try makeManager()
    let error = NSError(domain: "test", code: 1)
    XCTAssertFalse(manager.isEnabled)
    manager.reportCrash(error)
    XCTAssertFalse(FileManager.default.fileExists(atPath: reports.path))
    manager.enableCrashReporting()
    let reopened = try makeManager()
    XCTAssertTrue(reopened.isEnabled)
    reopened.reportCrash(error, context: "test")
    XCTAssertEqual(reopened.getCrashReports().map(\.context), ["test"])
    reopened.disableCrashReporting()
    XCTAssertFalse(try makeManager().isEnabled)
    reopened.reportCrash(error)
    XCTAssertEqual(reopened.getCrashReports().count, 1)
  }

  func testClearPreservesOtherFilesLinksAndDirectories() throws {
    let manager = try makeManager()
    manager.enableCrashReporting()
    manager.reportCrash(NSError(domain: "test", code: 1))
    XCTAssertEqual(manager.getCrashReports().count, 1)
    let notes = reports.appendingPathComponent("notes.json")
    let directory = reports.appendingPathComponent("crash_42.0.json")
    let link = reports.appendingPathComponent("crash_43.0.json")
    try Data("keep".utf8).write(to: notes)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: notes)
    try manager.deleteCrashReports()
    XCTAssertTrue(manager.getCrashReports().isEmpty)
    XCTAssertEqual(try Data(contentsOf: link), Data("keep".utf8))
    XCTAssertTrue(FileManager.default.fileExists(atPath: directory.path))
  }
}
