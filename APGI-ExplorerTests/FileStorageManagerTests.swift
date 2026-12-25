import XCTest

@testable import APGI_Explorer

@MainActor
final class FileStorageManagerTests: XCTestCase {
  private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  // swiftlint:disable:next implicitly_unwrapped_optional
  private var fileStorageManager: FileStorageManager!

  override func setUpWithError() throws {
    continueAfterFailure = false
    self.fileStorageManager = FileStorageManager(documentsDirectory: root)
  }

  override func tearDownWithError() throws {
    self.fileStorageManager?.stopAutomaticBackups()
    self.fileStorageManager = nil
    if FileManager.default.fileExists(atPath: root.path) {
      try FileManager.default.removeItem(at: root)
    }
  }

  func testBackupCleanupPreservesUnrelatedFilesAndDirectories() throws {
    let manager = try XCTUnwrap(fileStorageManager)
    XCTAssertTrue(try manager.listBackups().isEmpty)
    let folder = root.appendingPathComponent("Backups", isDirectory: true)
    let directory = folder.appendingPathComponent("backup_2026-12-02T12:00:01Z.json")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let notes = folder.appendingPathComponent("notes.json")
    let link = folder.appendingPathComponent("backup_2026-12-02T12:00:02Z.json")
    let backup = folder.appendingPathComponent("backup_2026-12-02T12:00:03Z.json")
    try Data("keep".utf8).write(to: notes)
    try Data().write(to: backup)
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: notes)
    XCTAssertEqual(try manager.listBackups().map(\.lastPathComponent), [backup.lastPathComponent])
    XCTAssertThrowsError(try manager.deleteBackup(at: notes))
    try manager.deletePersonalBackups()
    XCTAssertFalse(FileManager.default.fileExists(atPath: backup.path))
    XCTAssertEqual(try Data(contentsOf: link), Data("keep".utf8))
    XCTAssertTrue(FileManager.default.fileExists(atPath: directory.path))
  }

  func testCleanupRejectsLinkedFolder() throws {
    let manager = try XCTUnwrap(fileStorageManager)
    let other = root.appendingPathComponent("Other")
    try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
    let file = other.appendingPathComponent("backup_2026-12-02T12:00:00Z.json")
    try Data().write(to: file)
    try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("Backups"), withDestinationURL: other)
    XCTAssertThrowsError(try manager.deletePersonalBackups())
    XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
  }

  func testAppBackupRecognitionDoesNotMatchOtherJSONFiles() {
    XCTAssertTrue(FileStorageManager.isAppBackup(URL(fileURLWithPath: "/tmp/backup_2026-12-02T12:00:00Z.json")))
    XCTAssertFalse(FileStorageManager.isAppBackup(URL(fileURLWithPath: "/tmp/backup_notes.json")))
    XCTAssertFalse(FileStorageManager.isAppBackup(URL(fileURLWithPath: "/tmp/backup_2026-12-02T12:00:00Z_notes.json")))
    XCTAssertFalse(FileStorageManager.isAppBackup(URL(fileURLWithPath: "/tmp/backup_2026-12-02T12:00:00Z.txt")))
  }

  func testDefaultExportsDoNotOverwriteOrFollowLinkedFolders() throws {
    let manager = try XCTUnwrap(fileStorageManager)
    let profile = QuizProfile(id: UUID(), name: String(repeating: "界", count: 200),
                              dateCreated: Date(), dateModified: Date(), results: ["epsilon": 35])
    let first = try manager.exportProfile(profile)
    let second = try manager.exportProfile(profile)
    XCTAssertNotEqual(first, second)
    XCTAssertLessThan(first.lastPathComponent.utf8.count, 256)
    XCTAssertEqual(try manager.importProfile(from: first).results, profile.results)
    let directory = root.appendingPathComponent("Exports")
    let other = root.appendingPathComponent("Other")
    try FileManager.default.moveItem(at: directory, to: other)
    try FileManager.default.createSymbolicLink(at: directory, withDestinationURL: other)
    XCTAssertThrowsError(try manager.exportProfile(profile))
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: other.path).count, 2)
  }

  func testScheduleAutomaticBackups() throws {
    let manager = try XCTUnwrap(self.fileStorageManager)
    manager.scheduleAutomaticBackups()
    // Should not crash
    XCTAssertTrue(true)
  }

  func testStopAutomaticBackups() throws {
    let manager = try XCTUnwrap(self.fileStorageManager)
    manager.stopAutomaticBackups()
    // Should not crash
    XCTAssertTrue(true)
  }
}
