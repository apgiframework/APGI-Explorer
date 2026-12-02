import CoreData
import Foundation
import SwiftUI
import UniformTypeIdentifiers

#if os(macOS)
  import AppKit
#else
  import UIKit
#endif

struct SettingsView: View {
  @State private var selectedTab: SettingsTab = .general

  var body: some View {
    #if os(macOS)
      NavigationSplitView {
        self.settingsSidebar
          .navigationTitle("Settings")
          .listStyle(.sidebar)
          .frame(minWidth: 210)
      } detail: {
        self.settingsDetail(for: self.selectedTab)
          .appNavigationActions(showsSettings: false)
      }
      .frame(minWidth: 720, minHeight: 560)
    #else
      List {
        ForEach(SettingsSection.allCases, id: \.self) { section in
          Section(section.title) {
            ForEach(section.tabs, id: \.self) { tab in
              NavigationLink(value: tab) {
                Label(tab.title, systemImage: tab.icon)
              }
            }
          }
        }
      }
      .navigationTitle("Settings")
      .navigationDestination(for: SettingsTab.self) { tab in
        self.settingsDetail(for: tab)
      }
      .appNavigationActions(showsSettings: false)
    #endif
  }

  @ViewBuilder
  private func settingsDetail(for tab: SettingsTab) -> some View {
    switch tab {
    case .general:
      GeneralSettingsView()
    case .appearance:
      AppearanceSettingsView()
    case .charts:
      ChartsSettingsView()
    case .privacy:
      DataPrivacySettingsView()
    case .notifications:
      NotificationsSettingsView()
    case .exportBackup:
      ExportBackupSettingsView()
    }
  }

  @ViewBuilder
  private var settingsSidebar: some View {
    #if os(macOS)
      List(selection: self.$selectedTab) {
        self.settingsSections
      }
    #else
      List {
        self.settingsSections
      }
    #endif
  }

  @ViewBuilder
  private var settingsSections: some View {
    ForEach(SettingsSection.allCases, id: \.self) { section in
      Section(section.title) {
        ForEach(section.tabs, id: \.self) { tab in
          #if os(macOS)
            Label(tab.title, systemImage: tab.icon)
              .tag(tab)
          #else
            Button {
              self.selectedTab = tab
            } label: {
              HStack {
                Label(tab.title, systemImage: tab.icon)
                Spacer()
                if self.selectedTab == tab {
                  Image(systemName: "checkmark")
                    .foregroundStyle(.tint)
                }
              }
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          #endif
        }
      }
    }
  }
}

// MARK: - Settings Tab Enum

enum SettingsSection: CaseIterable {
  case preferences, data, system

  var title: String {
    switch self {
    case .preferences: "Preferences"
    case .data: "Data & Privacy"
    case .system: "System"
    }
  }

  var tabs: [SettingsTab] {
    switch self {
    case .preferences: [.general, .appearance, .charts]
    case .data:
      #if os(macOS)
        [.privacy, .exportBackup]
      #else
        [.privacy]
      #endif
    case .system: [.notifications]
    }
  }
}

enum SettingsTab: Hashable {
  case general, appearance, charts, privacy, notifications, exportBackup

  var title: String {
    switch self {
    case .general: "General"
    case .appearance: "Appearance"
    case .charts: "Charts"
    case .privacy: "Privacy"
    case .notifications: "Notifications"
    case .exportBackup: "Export & Backup"
    }
  }

  var icon: String {
    switch self {
    case .general: "gear"
    case .appearance: "paintbrush"
    case .charts: "chart.bar"
    case .privacy: "lock.shield"
    case .notifications: "bell"
    case .exportBackup: "square.and.arrow.up"
    }
  }
}

#Preview {
  NavigationStack {
    SettingsView()
  }
}

// MARK: - Settings Details

struct NotificationsSettingsView: View {
  @State private var authorizationMessage = "Checking notification permission…"
  @State private var isRequestingAuthorization = false
  @AppStorage("enableProfileUpdates") private var enableProfileUpdates = false
  @AppStorage("enableSystemAlerts") private var enableSystemAlerts = false

  var body: some View {
    Form {
      Section(header: Text("Profile & Data")) {
        Toggle("Profile Updates", isOn: self.$enableProfileUpdates)
          .help("Get notified about profile changes and insights")
      }

      Section(header: Text("System")) {
        Toggle("System Alerts", isOn: self.$enableSystemAlerts)
          .help("Receive alerts for system events and errors")
      }

      Section {
        Text(authorizationMessage)
        Button(isRequestingAuthorization ? "Requesting…" : "Enable Notifications") {
          isRequestingAuthorization = true
          Task {
            authorizationMessage = await NotificationManager.shared.requestAuthorizationIfNeeded()
            isRequestingAuthorization = false
          }
        }.disabled(isRequestingAuthorization)
        #if os(macOS)
        Text("You can change notification permission in System Settings → Notifications.")
          .font(.caption)
          .foregroundColor(.secondary)
        #else
        Text("You can change notification permission in Settings → Notifications.")
          .font(.caption)
          .foregroundColor(.secondary)
        #endif
      }
    }
    .navigationTitle("Notifications")
    .task { authorizationMessage = await NotificationManager.shared.authorizationSummary() }
  }
}

struct ExportBackupSettingsView: View {
  @AppStorage("backupFrequency") private var backupFrequency = "weekly"
  @AppStorage("autoBackupEnabled") private var autoBackup = false

  @Environment(\.showTooltips) private var tooltipsEnabled

  @State private var operationMessage = ""
  @State private var showOperationAlert = false
  @State private var isWorking = false

  var body: some View {
    Form {
      Section(header: Text("Backup Settings")) {
        Toggle("Enable Automatic Backups", isOn: self.$autoBackup)
          .conditionalHelp("Automatically backup data at scheduled intervals", when: tooltipsEnabled)

        if self.autoBackup {
          Picker("Backup Frequency", selection: self.$backupFrequency) {
            Text("Daily").tag("daily")
            Text("Weekly").tag("weekly")
            Text("Monthly").tag("monthly")
          }
          .pickerStyle(SegmentedPickerStyle())
          .conditionalHelp("How often to perform automatic backups", when: tooltipsEnabled)
          Text("Backups run while the app is open.")
            .font(.caption)
            .foregroundColor(.secondary)
        }

        Button("Backup Now") {
          self.createBackupNow()
        }
        .disabled(self.isWorking)
        .conditionalHelp("Create a backup immediately", when: tooltipsEnabled)
      }

      #if os(macOS)
      Section(header: Text("Data Management")) {
        Button("Import Backup") {
          self.importProfiles()
        }
        .disabled(self.isWorking)
        .conditionalHelp("Import profile data from file", when: tooltipsEnabled)
      }
      #endif
    }
    .navigationTitle("Export & Backup")
    .onChange(of: self.autoBackup) { _, enabled in
      if enabled {
        if !["daily", "weekly", "monthly"].contains(self.backupFrequency) {
          self.backupFrequency = "weekly"
        }
        FileStorageManager.shared.scheduleAutomaticBackups()
      } else {
        FileStorageManager.shared.stopAutomaticBackups()
      }
    }
    .onChange(of: self.backupFrequency) { _, newValue in
      if let frequency = BackupFrequency(rawValue: newValue) {
        UserDefaultsManager.shared.backupFrequency = frequency
        if self.autoBackup { FileStorageManager.shared.scheduleAutomaticBackups() }
      }
    }
    .alert("Export & Backup", isPresented: self.$showOperationAlert) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(self.operationMessage)
    }
  }

  private func createBackupNow() {
    self.isWorking = true
    Task {
      do {
        let url = try await FileStorageManager.shared.createBackup()
        await MainActor.run {
          self.operationMessage = "Backup created successfully at:\n\(url.path)"
          self.showOperationAlert = true
          self.isWorking = false
        }
      } catch {
        await MainActor.run {
          self.operationMessage = "Failed to create backup: \(error.localizedDescription)"
          self.showOperationAlert = true
          self.isWorking = false
        }
      }
    }
  }

  private func importProfiles() {
    #if os(macOS)
      let panel = NSOpenPanel()
      panel.allowedContentTypes = [.json]
      panel.canChooseFiles = true
      panel.canChooseDirectories = false
      panel.allowsMultipleSelection = false
      panel.title = "Import Backup"
      panel.message = "Select a backup JSON file to restore."

      panel.begin { response in
        guard response == .OK, let url = panel.url else { return }
        self.isWorking = true
        Task {
          do {
            try await FileStorageManager.shared.restoreBackup(from: url)
            await MainActor.run {
              self.operationMessage = "Backup restored successfully."
              self.showOperationAlert = true
              self.isWorking = false
            }
          } catch {
            await MainActor.run {
              self.operationMessage = "Failed to import backup: \(error.localizedDescription)"
              self.showOperationAlert = true
              self.isWorking = false
            }
          }
        }
      }
    #else
      self.operationMessage = "Import is currently available on macOS only."
      self.showOperationAlert = true
    #endif
  }
}
