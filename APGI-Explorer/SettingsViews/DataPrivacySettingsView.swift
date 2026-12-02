import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
  import AppKit
#endif

// MARK: - Data & Privacy Settings View

struct DataPrivacySettingsView: View {
  @AppStorage("privacyPolicyAccepted") private var privacyPolicyAccepted: Bool = false
  @AppStorage("crashReportingConsent") private var crashReportingConsent: Bool = false

  @Environment(\.showTooltips) private var tooltipsEnabled

  @State private var showingPrivacyPolicy = false
  @State private var showingDataExport = false
  @State private var showingDataDeletion = false
  @State private var operationMessage = ""
  @State private var showingOperationResult = false
  @State private var isWorking = false

  var body: some View {
    ScrollView {
      LazyVStack(spacing: 20) {
        // Privacy Status Section
        VStack(alignment: .leading, spacing: 12) {
          Text("Privacy Status")
            .font(.headline)
            .fontWeight(.semibold)

          HStack {
            Text("Privacy Policy Status")
            Spacer()
            Label(
              self.privacyPolicyAccepted ? "Accepted" : "Not Accepted",
              systemImage: self.privacyPolicyAccepted ? "checkmark.seal.fill" : "xmark.seal"
            )
            .foregroundColor(self.privacyPolicyAccepted ? .green : .red)
            .font(.caption)
          }
          .conditionalHelp("Policy acceptance is managed through onboarding and policy flow", when: tooltipsEnabled)
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(12)

        // Consent Management Section
        VStack(alignment: .leading, spacing: 12) {
          Text("Consent Management")
            .font(.headline)
            .fontWeight(.semibold)

          Toggle("Local Crash Reports", isOn: self.$crashReportingConsent)
            .conditionalHelp("Store crash reports locally; this release does not transmit them", when: tooltipsEnabled)
            .onChange(of: self.crashReportingConsent) { _, enabled in
              if enabled {
                CrashReportingManager.shared.enableCrashReporting()
              } else {
                CrashReportingManager.shared.disableCrashReporting()
              }
            }
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(12)

        // Data Management Section
        VStack(alignment: .leading, spacing: 12) {
          Text("Data Management")
            .font(.headline)
            .fontWeight(.semibold)

          Button("View Privacy Policy") {
            self.showingPrivacyPolicy = true
          }
          .buttonStyle(.bordered)

          #if os(macOS)
            Button("Export My Data") {
              self.showingDataExport = true
            }
            .buttonStyle(.bordered)
            .disabled(self.isWorking)
          #endif

          Button("Delete Local Questionnaire Data") {
            self.showingDataDeletion = true
          }
          .buttonStyle(.borderedProminent)
          .tint(.red)
          .disabled(self.isWorking)
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(12)
      }
      .padding()
    }
    .navigationTitle("Data & Privacy")
    .sheet(isPresented: self.$showingPrivacyPolicy) {
      PrivacyPolicyView()
        #if os(macOS)
          .frame(minWidth: 600, minHeight: 500)
        #endif
    }
    .alert("Export Data", isPresented: self.$showingDataExport) {
      Button("Cancel", role: .cancel) {
      }
      Button("Export") {
        self.exportData()
      }
    } message: {
      Text("Export all your profile data in a portable format.")
    }
    .alert("Delete Local Questionnaire Data", isPresented: self.$showingDataDeletion) {
      Button("Cancel", role: .cancel) {
      }
      Button("Delete", role: .destructive) {
        self.deleteAllData()
      }
    } message: {
      Text("This deletes saved profiles, questionnaire sessions, app-created backups, secure data and crash reports. "
        + "Exported files and app settings remain. Active questionnaires will close. This cannot be undone.")
    }
    .alert("Data & Privacy", isPresented: self.$showingOperationResult) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(self.operationMessage)
    }
  }

  private func exportData() {
    self.isWorking = true
    Task {
      do {
        let profiles = try await PersistenceController.shared.fetchProfiles()
        let export = UserDataExport(
          profiles: profiles,
          exportDate: Date(),
          appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
            ?? "Unknown",
          deviceInfo: ["platform": "macOS"]
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(export)

        #if os(macOS)
          let panel = NSSavePanel()
          panel.allowedContentTypes = [.json]
          panel.nameFieldStringValue = "APGI_UserData_\(Int(Date().timeIntervalSince1970)).json"
          panel.title = "Export My Data"
          panel.begin { response in
            guard response == .OK, let url = panel.url else {
              self.isWorking = false
              return
            }
            do {
              try data.write(to: url, options: .atomic)
              self.operationMessage = "Data exported successfully to:\n\(url.path)"
            } catch {
              self.operationMessage = "Export failed: \(error.localizedDescription)"
            }
            self.showingOperationResult = true
            self.isWorking = false
          }
        #else
          self.operationMessage = "Data export is currently available on macOS only."
          self.showingOperationResult = true
          self.isWorking = false
        #endif
      } catch {
        await MainActor.run {
          self.operationMessage = "Export failed: \(error.localizedDescription)"
          self.showingOperationResult = true
          self.isWorking = false
        }
      }
    }
  }

  private func deleteAllData() {
    self.isWorking = true
    PersistenceController.shared.beginPersonalDataDeletion()
    NotificationCenter.default.post(name: .personalDataDeletionStarted, object: nil)
    FileStorageManager.shared.beginPersonalDataDeletion()
    Task {
      var failures: [String] = []
      do { try await PersistenceController.shared.deletePersonalData() } catch { failures.append("Profiles and sessions: \(error.localizedDescription)") }
      for key in ["savedQuizState", "lastActiveProfileID", "lastQuizDate", "totalQuizzesCompleted", "lastBackupDate"] {
        UserDefaults.standard.removeObject(forKey: key)
      }
      do { try FileStorageManager.shared.deletePersonalBackups() } catch { failures.append("Backups: \(error.localizedDescription)") }
      do { try await SecurityManager.shared.clearAllSecureData() } catch { failures.append("Secure data: \(error.localizedDescription)") }
      do { try CrashReportingManager.shared.deleteCrashReports() } catch { failures.append("Crash reports: \(error.localizedDescription)") }
      PersistenceController.shared.endPersonalDataDeletion()
      FileStorageManager.shared.endPersonalDataDeletion()
      self.operationMessage = failures.isEmpty
        ? "Local questionnaire data was deleted. Exported files and app settings remain."
        : "Deletion was incomplete; some data may remain. \(failures.joined(separator: "; "))"
      self.showingOperationResult = true
      self.isWorking = false
    }
  }
}
