#if os(macOS) && DEBUG
import AppKit
import Foundation
import os.log

// MARK: - Main Execution

class ScreenshotAutomationRunner {
  static func run() {
    let environment = ProcessInfo.processInfo.environment["APGI_ENVIRONMENT"]?.lowercased() ?? "development"
    let arguments = CommandLine.arguments
    guard ["development", "staging"].contains(environment),
          !arguments.contains("--production"), !arguments.contains("--help"), !arguments.contains("-h") else {
      os_log("Screenshot automation is a Debug-only prototype. See Screenshots.md.")
      return
    }

    // Check screen recording permission
    guard ScreenRecordingPermission.hasPermission else {
      os_log("❌ Screen recording permission not granted")
      ScreenRecordingPermission.requestPermission()
      os_log("💡 Please grant permission in System Preferences and try again")
      return
    }

    os_log("✅ Screen recording permission granted")

    // Create configuration
    let config = ScreenshotConfig.default

    // Create logger
    let logger = Logger(enabled: config.enableLogging)

    // Create components
    let accessibilityManager = ScreenshotAccessibilityManager(logger: logger)
    let navigator = ScreenNavigator(accessibilityManager: accessibilityManager, logger: logger)
    let engine = ScreenshotAutomationEngine(config: config, logger: logger, navigator: navigator)

    os_log("🚀 Starting screenshot automation in development mode")
    os_log("📊 Output directory: %@", config.outputDirectory)
    os_log(
      "🎨 Appearance modes: %@", config.appearanceModes.map(\.displayName).joined(separator: ", "))
    os_log("📱 Resolutions: %@", config.resolutions.map(\.displayName).joined(separator: ", "))

    // Run automation
    engine.run()
  }
}
#endif
