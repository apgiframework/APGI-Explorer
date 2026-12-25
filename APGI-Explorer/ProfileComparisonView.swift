import Charts
import SwiftUI

// Chart data models are in ComparisonDataStructures.swift
// Chart views are in ComparisonChartViews.swift

struct ProfileComparisonView: View {
  @EnvironmentObject private var profileManager: ProfileManager
  @Environment(\.appDependencies) private var dependencies: AppDependencies

  @State private var selectedProfile1: QuizProfile?
  @State private var selectedProfile2: QuizProfile?
  @AppStorage("defaultComparisonMode") private var comparisonModeRaw: String = ComparisonMode.radar.rawValue
  @State private var lastComparedProfiles: [QuizProfile] = []

  private var safeComparisonMode: Binding<ComparisonMode> {
    Binding(
      get: {
        if let mode = ComparisonMode(rawValue: comparisonModeRaw) {
          return mode
        }
        return .radar
      },
      set: { newValue in
        comparisonModeRaw = newValue.rawValue
      }
    )
  }
  @State private var exportFailed = false
  @State private var showExportSheet = false
  @State private var exportData: Data?
  var body: some View {
    ScrollView {
      LazyVStack(spacing: 20) {
        // Header
        VStack(spacing: 8) {
          Text("Profile Comparison")
            .font(.largeTitle.bold())
            .foregroundColor(.primary)

          Text("Compare psychological profiles side by side")
            .font(.subheadline)
            .foregroundColor(.secondary)
        }
        .padding(.top, 20)
        .padding(.bottom, 10)

        // Profile Selection Cards
        HStack(spacing: 20) {
          self.profileSelectionCard(profile: self.$selectedProfile1, title: "Profile 1")
            .onChange(of: self.selectedProfile1) { _, _ in
              if self.selectedProfile1 != nil, self.selectedProfile2 != nil {
                self.performComparison()
              }
            }
          self.profileSelectionCard(profile: self.$selectedProfile2, title: "Profile 2")
            .onChange(of: self.selectedProfile2) { _, _ in
              if self.selectedProfile1 != nil, self.selectedProfile2 != nil {
                self.performComparison()
              }
            }
        }
        .padding(.horizontal)

        // Comparison Mode Picker with Icons
        VStack(alignment: .leading, spacing: 8) {
          Text("Visualization")
            .font(.headline)
            .padding(.horizontal)

          Picker("Comparison Mode", selection: safeComparisonMode) {
            ForEach(ComparisonMode.allCases) { mode in
              Label {
                Text(mode.rawValue)
              } icon: {
                Image(systemName: mode.icon)
              }
              .tag(mode)
            }
          }
          .pickerStyle(.segmented)
          .padding(.horizontal)
        }
        .padding(.vertical, 10)

        // Main Content Area
        if self.profileManager.isLoading {
          self.loadingView
        } else if let error = self.profileManager.error {
          self.errorView(error: error)
        } else if self.selectedProfile1 != nil, self.selectedProfile2 != nil {
          self.comparisonChart
            .transition(.opacity.combined(with: .scale(scale: 0.95)))

          self.comparisonSummary
            .padding(.top, 10)
        } else {
          self.emptyStateView
        }

        Spacer()
      }
      .padding()
    }
    .background(Color.gray.opacity(0.1).edgesIgnoringSafeArea(.all))
    .onAppear {
      // Trigger comparison if both profiles are already selected
      if self.selectedProfile1 != nil, self.selectedProfile2 != nil {
        self.performComparison()
      }
    }
    .onReceive(profileManager.$profiles) { profiles in
      let first = profiles.first { $0.id == selectedProfile1?.id }
      let second = profiles.first { $0.id == selectedProfile2?.id }
      if first != selectedProfile1 || second != selectedProfile2 {
        selectedProfile1 = first
        selectedProfile2 = second
        lastComparedProfiles.removeAll()
        showExportSheet = false
        exportData = nil
      }
    }
    .alert("The comparison could not be exported.", isPresented: $exportFailed) {
      Button("OK", role: .cancel) {}
    }
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Menu {
          Button(
            action: { self.exportComparison(asPDF: false) },
            label: {
              Label("Export as Image", systemImage: "square.and.arrow.up")
            })

          Button(
            action: { self.exportComparison(asPDF: true) },
            label: {
              Label("Export as PDF", systemImage: "doc.text")
            })
        } label: {
          Label("Export", systemImage: "square.and.arrow.up")
        }
        .disabled(self.selectedProfile1 == nil || self.selectedProfile2 == nil)
      }
    }
    .sheet(isPresented: self.$showExportSheet) {
      if let exportData {
        ShareSheet(items: [exportData])
      }
    }
  }

  private var comparisonChart: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text(
          "Comparison: \(self.selectedProfile1?.name ?? "Unknown") vs \(self.selectedProfile2?.name ?? "Unknown")"
        )
        .font(.headline)

        Spacer()

        Text((ComparisonMode(rawValue: comparisonModeRaw) ?? .radar).rawValue + " View")
          .font(.subheadline)
          .foregroundColor(.secondary)
      }
      .padding(.horizontal)

      if let profile1 = selectedProfile1, let profile2 = selectedProfile2 {
        ZStack {
          RoundedRectangle(cornerRadius: 12)
            .fill(AppColors.secondaryBackground)
            .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)

          VStack {
            switch safeComparisonMode.wrappedValue {
            case .radar:
              RadarComparisonChart(profile1: profile1, profile2: profile2)
                .frame(height: 420)
            case .bar:
              BarComparisonChart(profile1: profile1, profile2: profile2)
                .frame(height: 350)
            case .table:
              ComparisonTableView(profile1: profile1, profile2: profile2)
            case .line:
              LineComparisonChart(profile1: profile1, profile2: profile2)
                .frame(height: 350)
                .padding()
                .id("line-chart-\(profile1.id)-\(profile2.id)")
            }
          }
        }
        .padding(.horizontal)
      }
    }
  }

  private var emptyStateView: some View {
    VStack(spacing: 20) {
      Image(systemName: "chart.bar.doc.horizontal")
        .font(.system(size: 60))
        .foregroundColor(.secondary)
        .opacity(0.6)

      VStack(spacing: 8) {
        Text("No Profiles Selected")
          .font(.title2.bold())
          .foregroundColor(.primary)

        Text(
          "Select two saved profiles to compare your questionnaire scores."
        )
        .font(.body)
        .foregroundColor(.secondary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)
        .lineSpacing(4)
      }
      .padding(.vertical, 30)
      .frame(maxWidth: 500)
    }
    .frame(maxWidth: .infinity, minHeight: 400)
    .background(Color.gray.opacity(0.1))
    .cornerRadius(12)
    .padding(.horizontal)
    .padding(.vertical, 40)
  }

  private var loadingView: some View {
    VStack(spacing: 20) {
      LoadingIndicator(message: "Loading comparison...", size: .large)
        .padding()

      Text("Analyzing Profiles...")
        .font(.headline)
        .foregroundColor(.secondary)
    }
    .frame(maxWidth: .infinity, minHeight: 300)
  }

  private func errorView(error: Error) -> some View {
    VStack(spacing: 16) {
      Image(systemName: "exclamationmark.triangle")
        .font(.system(size: 40))
        .foregroundColor(.orange)

      VStack(spacing: 8) {
        Text("Error Loading Data")
          .font(.headline)

        Text(error.localizedDescription)
          .font(.subheadline)
          .foregroundColor(.secondary)
          .multilineTextAlignment(.center)
      }

      Button("Try Again") {
        Task {
          await self.loadProfiles()
        }
      }
      .buttonStyle(SecondaryButtonStyle())
      .padding(.top, 10)
    }
    .padding()
    .frame(maxWidth: .infinity, minHeight: 200)
    .background(Color.gray.opacity(0.1))
    .cornerRadius(12)
    .padding()
  }

  private var comparisonSummary: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Key Differences")
        .font(.headline)
        .padding(.horizontal)

      ZStack {
        RoundedRectangle(cornerRadius: 12)
          .fill(AppColors.secondaryBackground)
          .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)

        VStack(spacing: 16) {
          if let profile1 = selectedProfile1, let profile2 = selectedProfile2 {
            ForEach(ComparisonScore.rows(profile1, profile2)) { score in
              self.differenceItem(score)
            }
          }
        }
        .padding()
      }
      .padding(.horizontal)
    }
  }

  private func profileSelectionCard(profile: Binding<QuizProfile?>, title: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(title)
        .font(.headline)
        .foregroundColor(.secondary)

      Menu {
        Button(
          action: { profile.wrappedValue = nil },
          label: {
            Label("Select Profile...", systemImage: "person.crop.circle")
          })

        Divider()

        ForEach(self.getAvailableProfiles(), id: \.id) { quizProfile in
          Button(
            action: { profile.wrappedValue = quizProfile },
            label: {
              HStack {
                Text(quizProfile.name)
                if profile.wrappedValue?.id == quizProfile.id {
                  Image(systemName: "checkmark")
                }
              }
            })
        }
      } label: {
        HStack {
          Text(profile.wrappedValue?.name ?? "Select Profile...")
            .foregroundColor(profile.wrappedValue == nil ? .secondary : .primary)

          Spacer()

          Image(systemName: "chevron.down.circle.fill")
            .foregroundColor(.accentColor)
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
      }
      .buttonStyle(AppPlainButtonStyle())
    }
  }

  private func differenceItem(_ score: ComparisonScore) -> some View {
    let difference = abs(Double(score.value1) - Double(score.value2))
    return VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text(score.category).font(.subheadline.bold())
        Spacer()
        Text("\(difference.formatted()) \(difference == 1 ? "point" : "points") apart")
          .font(.caption.bold())
          .foregroundStyle(.secondary)
      }
      scoreBar(name: selectedProfile1?.name ?? "Profile 1", value: score.value1, color: .blue)
      scoreBar(name: selectedProfile2?.name ?? "Profile 2", value: score.value2, color: .orange)
    }
  }

  private func scoreBar(name: String, value: Int, color: Color) -> some View {
    HStack(spacing: 16) {
      Text(name)
        .font(.caption)
        .frame(width: 80, alignment: .leading)
      ProgressView(value: Double(min(100, max(0, value))), total: 100)
        .progressViewStyle(.linear)
        .tint(color)
        .accessibilityLabel(name)
        .accessibilityValue("\(value) points")
      Text(String(value))
        .font(.caption.monospacedDigit())
        .frame(width: 40, alignment: .trailing)
    }
  }

  private func getAvailableProfiles() -> [QuizProfile] {
    self.profileManager.profiles.sorted { $0.name < $1.name }
  }

  private func performComparison() {
    guard let profile1 = selectedProfile1, let profile2 = selectedProfile2 else { return }
    let profiles = [profile1, profile2]
    guard profiles != lastComparedProfiles else { return }
    lastComparedProfiles = profiles
    dependencies.getAnalyticsService().track(event: .comparisonStarted)
  }

  private func exportComparison(asPDF: Bool) {
    guard selectedProfile1 != nil, selectedProfile2 != nil else { return }
    let chart = comparisonChart.frame(width: 800).padding().background(AppColors.primaryBackground)
    let renderer = ImageRenderer(content: chart)
    if asPDF {
      exportData = Self.pdfData(using: renderer)
    } else {
      #if canImport(UIKit)
        exportData = renderer.uiImage?.pngData()
      #elseif canImport(AppKit)
        exportData = renderer.nsImage?.tiffRepresentation
      #endif
    }
    showExportSheet = exportData != nil
    exportFailed = exportData == nil
  }

  static func pdfData<Content: View>(using renderer: ImageRenderer<Content>) -> Data? {
    let data = NSMutableData()
    guard let consumer = CGDataConsumer(data: data as CFMutableData) else { return nil }
    renderer.render { size, draw in
      guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return }
      var bounds = CGRect(origin: .zero, size: size)
      guard let context = CGContext(consumer: consumer, mediaBox: &bounds, nil) else { return }
      context.beginPDFPage(nil)
      draw(context)
      context.endPDFPage()
      context.closePDF()
    }
    return data.length > 0 ? data as Data : nil
  }

  private func loadProfiles() async {
    await self.profileManager.loadProfiles()
  }
}
// Chart views moved to ComparisonChartViews.swift
// Data models moved to ComparisonDataStructures.swift
