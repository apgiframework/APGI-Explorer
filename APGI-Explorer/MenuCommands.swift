#if os(macOS)
import SwiftUI
import UniformTypeIdentifiers

struct MenuCommands: Commands {
  @ObservedObject var profileManager: ProfileManager
  @ObservedObject var stateModel: StateModel
  @Environment(\.openWindow) private var openWindow

  var body: some Commands {
    CommandGroup(after: .newItem) {
      Button("Import Profile…") { showImportPanel() }
        .keyboardShortcut("i", modifiers: [.command, .shift])
      Button("Export Profile…") { showExportPanel() }
        .keyboardShortcut("e", modifiers: .command)
        .disabled(profileManager.currentProfile == nil)
      Button("Create Backup") {
        perform {
          let url = try await FileStorageManager.shared.createBackup()
          NSWorkspace.shared.activateFileViewerSelecting([url])
        }
      }
      .keyboardShortcut("b", modifiers: [.command, .shift])
    }

    CommandGroup(after: .pasteboard) {
      Divider()
      Menu("Active Profile") {
        ForEach(profileManager.profiles) { profile in
          Button {
            profileManager.currentProfile = profile
            UserDefaultsManager.shared.lastActiveProfileID = profile.id
          } label: {
            if profile.id == profileManager.currentProfile?.id {
              Label(profile.name, systemImage: "checkmark")
            } else {
              Text(profile.name)
            }
          }
        }
      }
      .disabled(profileManager.profiles.isEmpty)
      Button("Duplicate Profile") {
        guard let current = profileManager.currentProfile else { return }
        perform { _ = try await profileManager.duplicateProfile(current) }
      }
      .keyboardShortcut("d", modifiers: .command)
      .disabled(profileManager.currentProfile == nil)
      Button("Delete Profile…") {
        guard let current = profileManager.currentProfile else { return }
        let alert = NSAlert()
        alert.messageText = "Delete “\(current.name)”?"
        alert.informativeText = "This removes the saved profile. Existing backups and exported copies remain."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Delete")
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        perform { try await profileManager.deleteProfile(current) }
      }
      .keyboardShortcut(.delete, modifiers: .command)
      .disabled(profileManager.currentProfile == nil)
    }

    CommandMenu("Explore") {
      Button("Show State Explorer") { openWindow(id: "state-explorer") }
        .keyboardShortcut("1", modifiers: .command)
      Button("Show Profile Comparison") { openWindow(id: "profile-comparison") }
        .keyboardShortcut("2", modifiers: .command)
      Button("Refresh Data") {
        Task {
          await profileManager.loadProfiles()
          await stateModel.loadStates()
        }
      }
      .keyboardShortcut("r", modifiers: .command)
    }

    CommandGroup(replacing: .help) {
      Button("APGI Explorer Help") { NSWorkspace.shared.open(APGIIdentifiers.website) }
        .keyboardShortcut("?", modifiers: .command)
      Button("Contact Support") { NSWorkspace.shared.open(APGIIdentifiers.support) }
    }
  }

  private func perform(_ action: @escaping @MainActor () async throws -> Void) {
    Task { @MainActor in
      do {
        try await action()
      } catch is CancellationError {
        return
      } catch {
        NSAlert(error: error).runModal()
      }
    }
  }

  private func showExportPanel() {
    guard let profile = profileManager.currentProfile else { return }
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.json]
    panel.nameFieldStringValue = ExportUtilities.generateExportFilename(profile: profile, format: .json)
    panel.title = "Export Profile"
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      _ = try FileStorageManager.shared.exportProfile(profile, to: url)
    } catch {
      NSAlert(error: error).runModal()
    }
  }

  private func showImportPanel() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.json]
    panel.allowsMultipleSelection = false
    panel.title = "Import Profile"
    guard panel.runModal() == .OK, let url = panel.url else { return }
    perform { try await profileManager.importProfile(from: url) }
  }
}
#endif
