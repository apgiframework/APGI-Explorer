import Combine
import Foundation
import os.log

/// These folders can contain unrelated files. Never follow a linked folder or
/// pass a directory to removeItem, which recursively removes its contents.
enum ManagedFiles {
  static func checkDirectory(_ directory: URL, create: Bool = false) throws -> Bool {
    let manager = FileManager.default
    if create { try manager.createDirectory(at: directory, withIntermediateDirectories: true) }
    do {
      // A stored URL may cache resource values from before a directory was replaced.
      let attributes = try manager.attributesOfItem(atPath: directory.path)
      guard (attributes[.type] as? FileAttributeType) == .typeDirectory else {
        throw PersistenceControllerError.directoryAccessFailed
      }
      return true
    } catch CocoaError.fileReadNoSuchFile where !create {
      return false
    }
  }

  static func matching(in directory: URL, named predicate: (URL) -> Bool) throws -> [URL] {
    guard try checkDirectory(directory) else { return [] }
    let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
    let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))
    return try files.filter { url in
      guard predicate(url) else { return false }
      let values = try url.resourceValues(forKeys: keys)
      return values.isRegularFile == true && values.isSymbolicLink == false
    }
  }
}

@MainActor
class FileStorageManager: ObservableObject {
  static let shared = FileStorageManager()

  private let fileManager = FileManager.default
  private var backupTimer: Timer?
  private var backupGeneration = 0
  private var deletionInProgress = false
  private var storageIsTemporary = false

  private lazy var documentsDirectory: URL = {
    if let url = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
      return url
    }

    // Fallback to Application Support instead of crashing.
    guard let appSupport = try? fileManager.url(
        for: .applicationSupportDirectory,
        in: .userDomainMask,
        appropriateFor: nil,
        create: true
      ) else {
      storageIsTemporary = true
      return fileManager.temporaryDirectory
    }

    let fallback = appSupport.appendingPathComponent("APGI-Explorer", isDirectory: true)
    do {
      try fileManager.createDirectory(at: fallback, withIntermediateDirectories: true)
      os_log(
        "Using fallback storage directory at %{private}@",
        log: OSLog.default,
        type: .error,
        fallback.path
      )
      return fallback
    } catch {
      storageIsTemporary = true
      os_log(
        "Failed to create fallback storage directory (%{private}@). Using temporary directory.",
        log: OSLog.default,
        type: .fault,
        error.localizedDescription
      )
      return fileManager.temporaryDirectory
    }
  }()

  private lazy var exportsDirectory: URL = {
    self.documentsDirectory.appendingPathComponent("Exports", isDirectory: true)
  }()

  private lazy var backupsDirectory: URL = {
    self.documentsDirectory.appendingPathComponent("Backups", isDirectory: true)
  }()

  init(documentsDirectory: URL? = nil) {
    if let documentsDirectory { self.documentsDirectory = documentsDirectory }
  }

  private func requireDurableStorage() throws {
    _ = documentsDirectory
    guard !storageIsTemporary else { throw PersistenceControllerError.directoryAccessFailed }
  }

  /// CRIT-003 Fix: Add free disk space calculation
  private var freeDiskSpace: UInt64 {
    do {
      let attributes = try fileManager.attributesOfFileSystem(forPath: self.documentsDirectory.path)
      return attributes[.systemFreeSize] as? UInt64 ?? 0
    } catch {
      return 0
    }
  }

  // MARK: - Profile Export/Import

  func exportProfile(_ profile: QuizProfile, to url: URL? = nil) throws -> URL {
    if url == nil {
      try requireDurableStorage()
      _ = try ManagedFiles.checkDirectory(exportsDirectory, create: true)
    }
    // CRIT-003 Fix: Check available disk space before export
    let requiredSpace: UInt64 = 1024 * 1024  // 1MB minimum estimate
    let availableSpace = self.freeDiskSpace
    guard availableSpace >= requiredSpace else {
      throw AppError.exportFailed(
        underlying: NSError(
          domain: NSPOSIXErrorDomain, code: Int(ENOSPC),
          userInfo: [
            NSLocalizedDescriptionKey:
              "Insufficient disk space for export. Required: \(requiredSpace / 1024)KB, Available: \(availableSpace / 1024)KB"
          ]))
    }

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601

    let data = try encoder.encode(profile)

    let destinationURL =
      url
      ?? self.exportsDirectory.appendingPathComponent(
        ExportUtilities.generateExportFilename(profile: profile, format: .json))

    do {
      try data.write(to: destinationURL, options: url == nil ? .withoutOverwriting : .atomic)
      return destinationURL
    } catch {
      // CRIT-003 Fix: Provide better error handling for write failures
      throw AppError.exportFailed(underlying: error)
    }
  }

  func importProfile(from url: URL) throws -> QuizProfile {
    let data = try Data(contentsOf: url)

    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601

    return try decoder.decode(QuizProfile.self, from: data)
  }

  // MARK: - Backup/Restore

  func createBackup() async throws -> URL {
    try requireDurableStorage()
    _ = try ManagedFiles.checkDirectory(backupsDirectory, create: true)
    guard !deletionInProgress else { throw CancellationError() }
    let generation = backupGeneration
    let timestamp = ISO8601DateFormatter().string(from: Date())
    let backupURL = self.backupsDirectory.appendingPathComponent("backup_\(timestamp).json")

    let profiles = try await PersistenceController.shared.fetchProfiles()
    guard !deletionInProgress, generation == backupGeneration else { throw CancellationError() }

    let backup = ProfileBackup(
      version: "1.0",
      createdAt: Date(),
      profiles: profiles,
      settings: captureSettings()
    )

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601

    let data = try encoder.encode(backup)
    try data.write(to: backupURL, options: .withoutOverwriting)

    return backupURL
  }

  func restoreBackup(from url: URL) async throws {
    let data = try Data(contentsOf: url)

    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601

    let backup = try decoder.decode(ProfileBackup.self, from: data)

    // Restore profiles
    for profile in backup.profiles {
      try await PersistenceController.shared.saveProfile(profile)
    }

    // Restore settings
    self.restoreSettings(backup.settings)
  }

  func listBackups() throws -> [URL] {
    try requireDurableStorage()
    // UTC timestamps written by createBackup sort chronologically by filename.
    return try ManagedFiles.matching(in: backupsDirectory, named: Self.isAppBackup)
      .sorted { $0.lastPathComponent > $1.lastPathComponent }
  }

  func deleteBackup(at url: URL) throws {
    guard let backup = try listBackups().first(where: { $0.standardizedFileURL == url.standardizedFileURL }) else {
      throw CocoaError(.fileWriteNoPermission)
    }
    try fileManager.removeItem(at: backup)
  }

  // MARK: - Automatic Backup Scheduling

  func scheduleAutomaticBackups() {
    // Stop existing timer
    self.stopAutomaticBackups()

    let frequency = UserDefaultsManager.shared.backupFrequency

    // Don't schedule if manual backup is selected
    guard frequency != .manual else { return }

    let interval = frequency.timeInterval
    guard interval > 0 else { return }

    // Check if backup is needed on background queue
    DispatchQueue.global(qos: .background).async {
      Task { await self.checkAndPerformBackup() }
    }

    // Schedule recurring backups on background queue
    self.backupTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
      DispatchQueue.global(qos: .background).async {
        Task { await self.checkAndPerformBackup() }
      }
    }
  }

  func stopAutomaticBackups() {
    backupGeneration += 1
    self.backupTimer?.invalidate()
    self.backupTimer = nil
  }

  func beginPersonalDataDeletion() {
    deletionInProgress = true
    backupGeneration += 1
    stopAutomaticBackups()
  }

  func endPersonalDataDeletion() {
    deletionInProgress = false
    if UserDefaults.standard.bool(forKey: "autoBackupEnabled") {
      scheduleAutomaticBackups()
    }
  }

  /// Only remove files created by this app; the shared Backups folder may contain other files.
  func deletePersonalBackups() throws {
    for url in try listBackups() {
      try fileManager.removeItem(at: url)
    }
  }

  static func isAppBackup(_ url: URL) -> Bool {
    guard url.pathExtension == "json" else { return false }
    let name = url.deletingPathExtension().lastPathComponent
    guard name.hasPrefix("backup_") else { return false }
    let stamp = String(name.dropFirst("backup_".count))
    let formatter = ISO8601DateFormatter()
    guard let date = formatter.date(from: stamp) else { return false }
    return formatter.string(from: date) == stamp
  }

  private func checkAndPerformBackup() {
    guard UserDefaults.standard.bool(forKey: "autoBackupEnabled"), !deletionInProgress else { return }
    let userDefaults = UserDefaultsManager.shared
    let frequency = userDefaults.backupFrequency

    // Skip if manual backup
    guard frequency != .manual else { return }

    // Check if enough time has passed since last backup
    if let lastBackupDate = userDefaults.lastBackupDate {
      let timeSinceLastBackup = Date().timeIntervalSince(lastBackupDate)
      guard timeSinceLastBackup >= frequency.timeInterval else { return }
    }

    // Perform backup
    Task {
      do {
        _ = try await self.createBackup()
        userDefaults.lastBackupDate = Date()
        os_log("Automatic backup completed successfully", log: OSLog.default, type: .info)
      } catch {
        os_log(
          "Automatic backup failed: %{private}@", log: OSLog.default, type: .error,
          error.localizedDescription)

        // Send system alert if enabled
        NotificationManager.shared.sendSystemAlert(
          title: "Backup Failed",
          message: "Automatic backup could not be completed: \(error.localizedDescription)"
        )
      }
    }
  }

  // MARK: - Helper Methods

  private func captureSettings() -> [String: Any] {
    let prefs = UserDefaultsManager.shared
    return [
      "preferredChartStyle": prefs.preferredChartStyle.rawValue,
      "theme": ThemeManager.shared.currentTheme.rawValue,
      "defaultComparisonMode": prefs.defaultComparisonMode.rawValue,
      "showChartGrid": UserDefaults.standard.object(forKey: "showChartGrid") as? Bool ?? true,
      "showTooltips": UserDefaults.standard.object(forKey: "showTooltips") as? Bool ?? true,
      "fontSize": UserDefaults.standard.object(forKey: "fontSize") as? Double ?? 16,
      "showConfidenceIndicators": prefs.showConfidenceIndicators,
      "autoSaveEnabled": prefs.autoSaveEnabled,
      "soundEffectsEnabled": prefs.soundEffectsEnabled,
      "hapticsEnabled": prefs.hapticsEnabled
      ]
  }

  private func restoreSettings(_ settings: [String: Any]) {
    let prefs = UserDefaultsManager.shared

    if let chartStyle = settings["preferredChartStyle"] as? String,
      let style = ChartStyle(rawValue: chartStyle) {
      prefs.preferredChartStyle = style
    }

    if let theme = settings["theme"] as? String,
      let appTheme = AppTheme(rawValue: theme) {
      prefs.theme = appTheme
      ThemeManager.shared.setTheme(appTheme)
    }
    if let raw = settings["defaultComparisonMode"] as? String, let mode = ComparisonMode(rawValue: raw) {
      prefs.defaultComparisonMode = mode
    }
    for key in ["showChartGrid", "showTooltips"] {
      if let value = settings[key] as? Bool { UserDefaults.standard.set(value, forKey: key) }
    }
    if let size = settings["fontSize"] as? NSNumber, (12...20).contains(size.doubleValue) {
      UserDefaults.standard.set(size.doubleValue, forKey: "fontSize")
    }

    if let showConfidence = settings["showConfidenceIndicators"] as? Bool {
      prefs.showConfidenceIndicators = showConfidence
    }

    if let autoSave = settings["autoSaveEnabled"] as? Bool {
      prefs.autoSaveEnabled = autoSave
    }

    if let sounds = settings["soundEffectsEnabled"] as? Bool { prefs.soundEffectsEnabled = sounds }
    if let haptics = settings["hapticsEnabled"] as? Bool { prefs.hapticsEnabled = haptics }
  }
}

struct ProfileBackup: Codable {
  let version: String
  let createdAt: Date
  let profiles: [QuizProfile]
  let settings: [String: Any]

  enum CodingKeys: String, CodingKey {
    case version, createdAt, profiles, settings
  }

  init(version: String, createdAt: Date, profiles: [QuizProfile], settings: [String: Any]) {
    self.version = version
    self.createdAt = createdAt
    self.profiles = profiles
    self.settings = settings
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.version = try container.decode(String.self, forKey: .version)
    self.createdAt = try container.decode(Date.self, forKey: .createdAt)
    self.profiles = try container.decode([QuizProfile].self, forKey: .profiles)
    self.settings = try container.decode([String: AnyCodable].self, forKey: .settings)
      .mapValues { $0.value }
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(self.version, forKey: .version)
    try container.encode(self.createdAt, forKey: .createdAt)
    try container.encode(self.profiles, forKey: .profiles)
    try container.encode(self.settings.mapValues { AnyCodable($0) }, forKey: .settings)
  }
}

struct AnyCodable: Codable {
  let value: Any

  init(_ value: Any) {
    self.value = value
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()

    if let bool = try? container.decode(Bool.self) {
      self.value = bool
    } else if let int = try? container.decode(Int.self) {
      self.value = int
    } else if let double = try? container.decode(Double.self) {
      self.value = double
    } else if let string = try? container.decode(String.self) {
      self.value = string
    } else {
      self.value = ""
    }
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()

    switch self.value {
    case let bool as Bool:
      try container.encode(bool)
    case let int as Int:
      try container.encode(int)
    case let double as Double:
      try container.encode(double)
    case let string as String:
      try container.encode(string)
    default:
      try container.encodeNil()
    }
  }
}
