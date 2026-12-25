import StoreKit
import SwiftUI

#if canImport(UIKit)
  import UIKit
#endif

#if canImport(AppKit)
  import AppKit
#endif

struct ResultsView: View {
  @ObservedObject var quizModel: QuizModel
  var body: some View {
    if let profile = quizModel.calculateScore().profile {
      PersonalResultsView(quizModel: quizModel, apgiProfile: profile)
    } else {
      VStack(spacing: 12) {
        Text("Result unavailable").font(.title2)
        Text("Answer all 35 questions with valid options before viewing or saving a result.")
      }.padding()
    }
  }
}

private struct PersonalResultsView: View {
  @EnvironmentObject private var profileManager: ProfileManager
  @ObservedObject var quizModel: QuizModel
  @State private var profileName = ""
  @State private var showSavedAlert = false
  @State private var savedProfileName = ""
  @State private var toast: ToastMessage?
  @State private var selectedTab = 0
  @State private var isSaving = false
  @Environment(\.appDependencies) private var dependencies

  private var analytics: AnalyticsService {
    self.dependencies.getAnalyticsService()
  }

  let apgiProfile: APGIProfile

  private var profileType: APGIProfileType {
    ProfileManager.determineProfileType(for: self.apgiProfile)
  }

  private var profileColor: Color {
    switch self.profileType {
    case .sensitiveIntegrator: .errorYellow
    case .analyticalGuard: .thresholdBlue
    case .adaptiveBalancer: .neuromodGreen
    case .openExplorer: .workspacePurple
    case .contemplativeAnchor: .inactiveSlate
    case .somaticNavigator: .workspacePurple
    case .cognitiveArchitect: .neuromodGreen
    case .dynamicResponder: .precisionRed
    }
  }

  @State private var showingExportSheet = false

  var body: some View {
    ScrollView {
      VStack(spacing: APGISpacing.lg) {
        Text("Exploratory self-report · Local to this device")
          .font(.subheadline).foregroundStyle(.secondary)
        Text("These summaries describe your answers. They have not been validated as measures of cognitive or psychological traits.")
          .font(.caption).foregroundStyle(.secondary)
        self.profileHeaderView

        Picker("View", selection: self.$selectedTab) {
          Text("Overview").tag(0)
          Text("Details").tag(1)
          Text("Reflection").tag(2)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, APGISpacing.md)

        Group {
          switch self.selectedTab {
          case 0: self.overviewTab
          case 1: self.detailsTab
          case 2: InsightSection(title: "Reflection", items: profileType.strategies, accentColor: .blue)
          default: self.overviewTab
          }
        }

        self.saveProfileSection
      }
      .padding(APGISpacing.lg)
    }
    .navigationTitle("Your APGI Profile")
    .background(Color.spaceBlack)
    .toolbar {
      #if os(macOS)
        ToolbarItem(placement: .automatic) {
          Button(
            action: { self.showingExportSheet = true },
            label: {
              Image(systemName: "square.and.arrow.up")
                .foregroundColor(.thresholdBlue)
            })
        }
      #endif
    }
    .sheet(isPresented: self.$showingExportSheet) {
      ExportView(profileManager: self.profileManager, profile: self.createTemporaryProfile())
    }
    .alert("Profile Saved!", isPresented: self.$showSavedAlert) {
      Button("OK", role: .cancel) {
      }
    } message: {
      Text("Your results have been saved to '\(self.savedProfileName)'.")
    }
    .toast(self.$toast)
    .onAppear {
      self.analytics.track(event: .quizCompleted)
    }
  }

  private var profileHeaderView: some View {
    StandardCard {
      VStack(spacing: APGISpacing.md) {
        Text(self.profileType.rawValue)
          .font(APGITypography.h1)
          .foregroundColor(.primary)
          .padding()
          .background(
            RoundedRectangle(cornerRadius: APGIRadius.standard)
              .fill(self.profileColor.opacity(0.2))
          )

        Text(self.profileType.description)
          .font(APGITypography.body)
          .multilineTextAlignment(.center)
          .foregroundColor(.secondary)

        APGIRadarChart(profile: self.apgiProfile)
          .frame(height: 250)
        VStack(alignment: .leading, spacing: 4) {
          ForEach(Array(ScoreLabels.approved.enumerated()), id: \.offset) { index, label in
            Text("\(index + 1). \(label)")
          }
        }
        .font(.caption)
      }
    }
  }

  private var overviewTab: some View {
    VStack(alignment: .leading, spacing: APGISpacing.md) {
      ParameterCardView(
        name: ScoreLabels.reactivity,
        value: self.apgiProfile.epsilon,
        interpretation: "This average describes your answers without comparing them to other people.",
        color: .precisionRed
      )

      ParameterCardView(
        name: ScoreLabels.prioritisation,
        value: self.apgiProfile.precision,
        interpretation: "Items 7 and 9 are categorical and excluded from this average.",
        color: .neuromodGreen
      )

      ParameterCardView(
        name: ScoreLabels.threshold,
        value: self.apgiProfile.threshold,
        interpretation: "This average describes your answers without comparing them to other people.",
        color: .thresholdBlue
      )

      ParameterCardView(
        name: ScoreLabels.bodySignal,
        value: self.apgiProfile.somaticBias,
        interpretation: "This average describes your answers without comparing them to other people.",
        color: .workspacePurple
      )
    }
  }

  private var detailsTab: some View {
    StandardCard {
      VStack(alignment: .leading, spacing: APGISpacing.md) {
        Text("Additional answer groups")
          .font(APGITypography.h3)

        InfoRow(title: "Interaction responses", value: "\(Int(self.apgiProfile.interactionScore.rounded())) / 100")
        InfoRow(
          title: "Change and recovery responses", value: "\(Int(self.apgiProfile.temporalStability.rounded())) / 100")
        InfoRow(title: "Context sensitivity responses", value: "\(Int(self.apgiProfile.environmentalFit.rounded())) / 100")
        Text(ScientificProvenance.additionalGroupsNotice)
          .font(.caption).foregroundStyle(.secondary)
      }
    }
  }

  private var saveProfileSection: some View {
    StandardCard {
      VStack(alignment: .leading, spacing: APGISpacing.md) {
        Text("Save Your Results")
          .font(APGITypography.h3)

        TextField("Profile Name", text: self.$profileName)
          .disabled(isSaving)
          .textFieldStyle(.roundedBorder)

        LoadingButton(
          title: "Save to Profile",
          isLoading: self.isSaving,
          style: self.profileName.isEmpty ? SecondaryButtonStyle() : PrimaryButtonStyle(),
          action: self.saveProfile
        )
        .disabled(self.profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
  }

  private func saveProfile() {
    guard !isSaving else { return }
    isSaving = true
    Task {
      defer { isSaving = false }
      do {
        // MED-003 Fix: Check for duplicate profile names
        let trimmedProfileName = self.profileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedProfileName.isEmpty else {
          throw AppError.invalidParameters
        }

        // Check for existing profile with same name
        let existingProfiles = try await PersistenceController.shared.fetchProfiles()
        let duplicateExists = existingProfiles.contains {
          $0.name.lowercased() == trimmedProfileName.lowercased()
        }

        if duplicateExists {
          throw AppError.profileGenerationFailed
        }

        _ = try await self.profileManager.createProfile(
          name: trimmedProfileName,
          results: self.quizModel.calculateRawScore(),
          provenance: .current
        )
        self.analytics.track(event: .profileCreated)
        #if os(iOS)
          if let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first {
            AppStore.requestReview(in: windowScene)
          }
        #endif
        await MainActor.run {
          self.savedProfileName = trimmedProfileName
          self.showSavedAlert = true
          self.profileName = ""
        }
      } catch {
        await MainActor.run {
          self.toast = .error("Failed to save profile: \(error.localizedDescription)")
        }
      }
    }
  }

  private func createTemporaryProfile() -> QuizProfile {
    QuizProfile(
      id: UUID(),
      name: self.profileName.isEmpty ? "My Profile" : self.profileName,
      dateCreated: Date(),
      dateModified: Date(),
      results: self.quizModel.calculateRawScore(),
      provenance: .current
    )
  }

}

private struct ParameterCardView: View {
  let name: String
  let value: Double
  let interpretation: String
  let color: Color

  private var progress: Double {
    max(0, min(self.value / 100, 1))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(self.name)
          .font(.headline)
        Spacer()
        Text("\(Int(self.value.rounded()))")
          .font(.title)
          .fontWeight(.bold)
          .foregroundColor(self.color)
      }

      ProgressView(value: self.progress)
        .tint(self.color)

      Text(self.interpretation)
        .font(.subheadline)
        .foregroundColor(.secondary)
    }
    .padding()
    .background(
      RoundedRectangle(cornerRadius: 16)
        .fill(Color.adaptiveBackground)
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 4)
    )
  }
}

private struct InfoRow: View {
  let title: String
  let value: String

  var body: some View {
    HStack {
      Text(self.title)
      Spacer()
      Text(self.value)
        .fontWeight(.semibold)
    }
    .foregroundColor(.primary)
  }
}

private struct InsightSection: View {
  let title: String
  let items: [String]
  let accentColor: Color

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(self.title)
        .font(.headline)

      ForEach(self.items, id: \.self) { item in
        HStack(alignment: .top, spacing: 8) {
          Circle()
            .fill(self.accentColor)
            .frame(width: 8, height: 8)
            .padding(.top, 6)
          Text(item)
            .foregroundColor(.primary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .padding()
    .background(
      RoundedRectangle(cornerRadius: 16)
        .fill(Color.adaptiveBackground)
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 4)
    )
  }
}

struct APGIRadarChart: View {
  @AppStorage("showChartGrid") private var showChartGrid = true
  let profile: APGIProfile

  static func safeChartSize(_ size: CGSize) -> CGSize {
    CGSize(
      width: size.width.isFinite ? max(0, size.width) : 0,
      height: size.height.isFinite ? max(0, size.height) : 0
    )
  }

  static func radius(for size: CGSize) -> CGFloat {
    let safeSize = safeChartSize(size)
    return max(0, min(safeSize.width, safeSize.height) / 2 - 20)
  }

  private var normalizedValues: [Double] {
    [
      self.profile.epsilon, self.profile.precision, self.profile.threshold,
      self.profile.somaticBias
    ]
      .map { max(0, min($0 / 100, 1)) }
  }

  private func makeAxisAngles(count: Int) -> [Double] {
    guard count > 0 else { return [] }
    let step = (2 * .pi) / Double(count)
    return (0..<count).map { Double($0) * step - .pi / 2 }
  }

  private func makeRadarPoints(center: CGPoint, radius: Double, angles: [Double], values: [Double]) -> [CGPoint] {
    zip(angles, values).map { angle, value in
      CGPoint(
        x: center.x + cos(angle) * radius * value,
        y: center.y + sin(angle) * radius * value
      )
    }
  }

  var body: some View {
    GeometryReader { geometry in
      let size = Self.safeChartSize(geometry.size)
      let center = CGPoint(x: size.width / 2, y: size.height / 2)
      let radius = Self.radius(for: size)
      let axisAngles = self.makeAxisAngles(count: self.normalizedValues.count)
      let radarPoints = self.makeRadarPoints(
        center: center,
        radius: radius,
        angles: axisAngles,
        values: self.normalizedValues
      )
      let radarShape = self.makeRadarPath(from: radarPoints)

      ZStack {
        if showChartGrid {
          ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { scale in
            Circle()
              .stroke(Color.gray.opacity(0.2), lineWidth: 1)
              .frame(width: radius * 2 * scale, height: radius * 2 * scale)
              .position(center)
          }

        }
        ForEach(axisAngles.indices, id: \.self) { index in
          let angle = axisAngles[index]
          Path { path in
            path.move(to: center)
            let endpoint = CGPoint(
              x: center.x + cos(angle) * radius,
              y: center.y + sin(angle) * radius
            )
            path.addLine(to: endpoint)
          }
          .stroke(Color.gray.opacity(0.3), lineWidth: 1)
        }

        radarShape
          .fill(Color.blue.opacity(0.3))
        radarShape
          .stroke(Color.blue, lineWidth: 2)

        Text("1").position(x: center.x, y: 15)
        Text("2").position(x: size.width - 15, y: center.y)
        Text("3").position(x: center.x, y: size.height - 15)
        Text("4").position(x: 15, y: center.y)
      }
    }
    .aspectRatio(1, contentMode: .fit)
    .accessibilityHidden(true)
  }

  private func makeRadarPath(from points: [CGPoint]) -> Path {
    var path = Path()
    for (index, point) in points.enumerated() {
      if index == 0 {
        path.move(to: point)
      } else {
        path.addLine(to: point)
      }
    }
    path.closeSubpath()
    return path
  }
}
