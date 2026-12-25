import SwiftUI
import os.log

struct ExportView: View {
  @Environment(\.presentationMode) var presentationMode
  @ObservedObject var profileManager: ProfileManager
  private(set) var profile: QuizProfile
  @AppStorage("exportFormat") private var exportFormat: ExportFormat = .json
  @State private var isExporting = false
  @State private var showShareSheet = false
  @State private var exportFileURL: URL?
  @State private var toast: ToastMessage?
  @State private var profileType: APGIProfileType = .adaptiveBalancer
  @State private var apgiProfile: APGIProfile = .init(
    epsilon: 0, precision: 0, threshold: 0, somaticBias: 0, interactionScore: 0,
    temporalStability: 0, environmentalFit: 0)

  private var previewSection: some View {
    Section(header: Text("Preview")) {
      VStack(alignment: .leading, spacing: 8) {
        Text("Profile: \(self.profile.name)")
          .font(.headline)

        Text("Type: \(self.profileType.rawValue)")
          .font(.subheadline)
          .foregroundColor(.secondary)

        Divider()

        Text(self.profileType.description)
          .font(.body)
          .padding(.vertical, 4)

        Divider()

        // Show a preview of the scores
        VStack(alignment: .leading, spacing: 4) {
          ScoreRow(parameter: ScoreLabels.reactivity, value: self.apgiProfile.epsilon)
          ScoreRow(parameter: ScoreLabels.prioritisation, value: self.apgiProfile.precision)
          ScoreRow(parameter: ScoreLabels.threshold, value: self.apgiProfile.threshold)
          ScoreRow(parameter: ScoreLabels.bodySignal, value: self.apgiProfile.somaticBias)
          ScoreRow(parameter: "Interaction responses", value: self.apgiProfile.interactionScore)
          ScoreRow(parameter: "Change and recovery responses", value: self.apgiProfile.temporalStability)
          ScoreRow(parameter: "Context sensitivity responses", value: self.apgiProfile.environmentalFit)
          Text(ScientificProvenance.additionalGroupsNotice).font(.caption).foregroundStyle(.secondary)
        }
      }
      .padding(.vertical, 8)
    }
  }

  var body: some View {
    NavigationView {
      Form {
        Section(header: Text("Export Format")) {
          Picker("Format", selection: self.$exportFormat) {
            ForEach(ExportCategory.allCases, id: \.self) { category in
              Section(header: Text(category.rawValue)) {
                ForEach(category.formats, id: \.self) { format in
                  Text(format.rawValue).tag(format)
                }
              }
            }
          }
          .pickerStyle(MenuPickerStyle())

          Text(self.exportFormat.description)
            .font(.caption)
            .foregroundColor(.secondary)
        }

        self.previewSection
      }
      .navigationTitle("Export Profile")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            self.presentationMode.wrappedValue.dismiss()
          }
        }
        ToolbarItem(placement: .primaryAction) {
          LoadingButton(title: "Export", isLoading: self.isExporting, action: self.exportProfile)
        }
      }
      .onAppear {
        if !exportFormat.category.formats.contains(exportFormat) { exportFormat = .json }
        Task {
          self.profileType = await self.profileManager.determineProfileType(
            for: self.profile.results)
          self.apgiProfile = await self.profileManager.enhancedProfile(from: self.profile.results)
        }
      }
      .sheet(isPresented: self.$showShareSheet) {
        if let url = exportFileURL {
          ShareSheet(items: [url])
        }
      }
      .toast(self.$toast)
    }
  }

  private func exportProfile() {
    self.isExporting = true

    Task(priority: .userInitiated) { @MainActor in
      do {
        let startTime = Date()
        let format = self.exportFormat
        let url = await self.profileManager.getExportURL(for: self.profile, format: format)
        if let exportURL = url {
          self.exportFileURL = exportURL
          self.showShareSheet = true

          let duration = Date().timeIntervalSince(startTime)
          if duration > 2.0 {
            os_log("Export completed in %.2f seconds", duration)
          }

          self.toast = .success("Profile exported successfully as \(format.rawValue)")
        } else {
          throw AppError.exportFailed(
            underlying: NSError(
              domain: "ExportError", code: 1,
              userInfo: [
                NSLocalizedDescriptionKey: "Failed to generate export file"
              ]))
        }
      } catch {
        self.toast = .error("Export failed: \(error.localizedDescription)")
      }

      self.isExporting = false
    }
  }
}

struct ScoreRow: View {
  let parameter: String
  let value: Double

  var body: some View {
    HStack {
      Text(self.parameter)
        .font(.subheadline)
      Spacer()
      Text(self.value.formatted(.number.precision(.fractionLength(0))))
        .font(.body.monospacedDigit())
        .foregroundColor(self.scoreColor)
    }
  }

  private var scoreColor: Color {
    switch self.value {
    case 0..<25: .red
    case 25..<40: .orange
    case 40..<60: .yellow
    case 60..<75: .green
    case 75...100: .blue
    default: .primary
    }
  }
}

// MARK: - Preview

struct ExportView_Previews: PreviewProvider {
  static var previews: some View {
    let profileManager = ProfileManager()
    let testProfile = QuizProfile(
      id: UUID(),
      name: "Test Profile",
      dateCreated: Date(),
      dateModified: Date(),
      results: ["epsilon": 75, "precision": 60, "threshold": 45, "somatic": 30]
    )

    return ExportView(profileManager: profileManager, profile: testProfile)
  }
}
