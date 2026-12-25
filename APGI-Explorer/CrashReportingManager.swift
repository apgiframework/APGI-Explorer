import Combine
import Foundation
import os.log

#if os(iOS)
  import UIKit
#endif

// MARK: - Crash Reporting Manager

class CrashReportingManager: ObservableObject {
  static let shared: CrashReportingManager = {
    let manager = CrashReportingManager()
    // Foundation and Swift allocation are unsafe in a fatal signal handler.
    // Leave native signals to the operating system.
    NSSetUncaughtExceptionHandler(handleUncaughtException)
    return manager
  }()

  @Published private(set) var isEnabled: Bool
  private let defaults: UserDefaults
  private let directory: URL?

  init(defaults: UserDefaults = .standard,
       documentsDirectory: URL? = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first) {
    self.defaults = defaults
    self.directory = documentsDirectory?.appendingPathComponent("CrashReports", isDirectory: true)
    self.isEnabled = defaults.bool(forKey: "crashReportingConsent")
  }

  private func reportFiles() throws -> [URL] {
    guard let directory else { throw PersistenceControllerError.directoryAccessFailed }
    return try ManagedFiles.matching(in: directory) { url in
      let file = url.lastPathComponent
      guard file.hasPrefix("crash_"), file.hasSuffix(".json"),
            let timestamp = Double(file.dropFirst(6).dropLast(5)), timestamp.isFinite else { return false }
      return file == "crash_\(timestamp).json"
    }
  }

  func enableCrashReporting() {
    self.isEnabled = true
    defaults.set(true, forKey: "crashReportingConsent")
  }

  func disableCrashReporting() {
    self.isEnabled = false
    defaults.set(false, forKey: "crashReportingConsent")
  }

  func reportCrash(_ error: Error, context: String = "") {
    guard self.isEnabled else { return }

    let crashReport = CrashReport(
      error: error,
      context: context,
      timestamp: Date(),
      deviceInfo: collectDeviceInfo(),
      appVersion: getAppVersion()
    )

    self.saveCrashReport(crashReport)
  }

  private func collectDeviceInfo() -> [String: String] {
    var deviceInfo: [String: String] = [:]

    #if os(iOS)
      deviceInfo["deviceModel"] = UIDevice.current.model
      deviceInfo["systemName"] = UIDevice.current.systemName
      deviceInfo["systemVersion"] = UIDevice.current.systemVersion
      deviceInfo["orientation"] = String(describing: UIDevice.current.orientation)
    #elseif os(macOS)
      deviceInfo["deviceModel"] = "Mac"
      deviceInfo["systemName"] = "macOS"
      deviceInfo["systemVersion"] = ProcessInfo.processInfo.operatingSystemVersionString
    #endif

    deviceInfo["appVersion"] = self.getAppVersion()
    deviceInfo["buildNumber"] = self.getBuildNumber()

    return deviceInfo
  }

  private func getAppVersion() -> String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
  }

  private func getBuildNumber() -> String {
    Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
  }

  private func saveCrashReport(_ report: CrashReport) {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601

    do {
      let data = try encoder.encode(report)
      guard let directory else { throw PersistenceControllerError.directoryAccessFailed }
      _ = try ManagedFiles.checkDirectory(directory, create: true)
      let fileURL = directory.appendingPathComponent(
        "crash_\(report.timestamp.timeIntervalSince1970).json")
      try data.write(to: fileURL, options: .withoutOverwriting)
    } catch {
      os_log(
        "Failed to save crash report: %{public}@", log: OSLog.default, type: .error,
        error.localizedDescription)
    }
  }

  func getCrashReports() -> [CrashReport] {
    guard let files = try? reportFiles() else { return [] }

    var reports: [CrashReport] = []
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601

    for file in files {
      do {
        let data = try Data(contentsOf: file)
        let report = try decoder.decode(CrashReport.self, from: data)
        reports.append(report)
      } catch {
        os_log(
          "Failed to decode crash report from %{public}@: %{public}@", log: OSLog.default,
          type: .error, file.lastPathComponent, error.localizedDescription)
      }
    }

    return reports.sorted { $0.timestamp > $1.timestamp }
  }

  func clearCrashReports() {
    do {
      try deleteCrashReports()
    } catch {
      os_log("Failed to clear crash reports: %{public}@", log: OSLog.default, type: .error,
             error.localizedDescription)
    }
  }

  func deleteCrashReports() throws {
    for file in try reportFiles() {
      try FileManager.default.removeItem(at: file)
    }
  }
}

// MARK: - Crash Report Model

struct CrashReport: Codable {
  let error: String
  let context: String
  let timestamp: Date
  let deviceInfo: [String: String]
  let appVersion: String
  let stackTrace: String?

  init(
    error: Error, context: String, timestamp: Date, deviceInfo: [String: String], appVersion: String
  ) {
    self.error = error.localizedDescription
    self.context = context
    self.timestamp = timestamp
    self.deviceInfo = deviceInfo
    self.appVersion = appVersion
    self.stackTrace = Thread.callStackSymbols.joined(separator: "\n")
  }
}

// MARK: - Exception Handlers

private func handleUncaughtException(exception: NSException) {
  let error = NSError(
    domain: "UncaughtException", code: -1,
    userInfo: [
      NSLocalizedDescriptionKey: exception.reason ?? "Unknown exception",
      "exceptionName": exception.name.rawValue,
      "exceptionReason": exception.reason ?? ""
    ])

  CrashReportingManager.shared.reportCrash(error, context: "Uncaught Exception")
}
