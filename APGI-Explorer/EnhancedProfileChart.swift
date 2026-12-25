import Charts
import SwiftUI

struct EnhancedProfileChart: View {
  let profile: APGIProfile
  let comparisonProfiles: [APGIProfile]

  @ObservedObject private var performanceManager = PerformanceManager.shared

  @Environment(\.animationSpeed) private var animationSpeed

  @AppStorage("preferredChartStyle") private var defaultChartStyle: ChartStyle = .radar
  @AppStorage("showChartGrid") internal var showChartGrid: Bool = true
  @AppStorage("animateCharts") var animateCharts: Bool = true
  @AppStorage("chartColorScheme") var chartColorScheme: String = "default"

  /// Color scheme based on setting
  var chartColors: [Color] {
    switch chartColorScheme {
    case "colorful":
      return [.red, .orange, .yellow, .green, .blue, .purple, .pink]
    case "monochrome":
      return [.gray, .gray.opacity(0.7), .gray.opacity(0.5), .gray.opacity(0.3)]
    default:
      return [.blue, .green, .orange, .purple]
    }
  }

  /// Grid visibility modifier
  var gridVisibility: Visibility {
    showChartGrid ? .automatic : .hidden
  }

  /// Computed animation duration based on both animateCharts setting and animationSpeed
  internal var chartAnimation: Animation? {
    guard animateCharts else { return nil }
    let baseDuration = 0.3
    let adjustedDuration = baseDuration.adjustedForAnimationSpeed(animationSpeed)
    return .easeInOut(duration: adjustedDuration)
  }
  @AppStorage("showDataPoints") internal var showDataPoints: Bool = true
  @AppStorage("showValuesOnBars") internal var showValuesOnBars: Bool = true
  @AppStorage("normalizeValues") internal var normalizeValues: Bool = true
  @AppStorage("showDifferencesOnly") var showDifferencesOnly: Bool = false

  internal var profileDataPoints: [ChartDataPoint] {
    [
      ChartDataPoint(
        parameter: ScoreLabels.reactivity, value: profile.epsilon,
        profileName: String(describing: self.profile.epsilonCategory).capitalized),
      ChartDataPoint(
        parameter: ScoreLabels.prioritisation, value: self.profile.precision,
        profileName: String(describing: self.profile.precisionCategory).capitalized),
      ChartDataPoint(
        parameter: ScoreLabels.threshold, value: self.profile.threshold,
        profileName: String(describing: self.profile.thresholdCategory).capitalized),
      ChartDataPoint(
        parameter: ScoreLabels.bodySignal, value: self.profile.somaticBias,
        profileName: String(describing: self.profile.somaticCategory).capitalized)
    ]
  }

  var comparisonData: [ChartDataPoint] {
    var data: [ChartDataPoint] = []

    // Add main profile data
    data.append(contentsOf: [
      ChartDataPoint(
        parameter: ScoreLabels.reactivity, value: self.profile.epsilon, profileName: "Current"),
      ChartDataPoint(
        parameter: ScoreLabels.prioritisation, value: self.profile.precision, profileName: "Current"),
      ChartDataPoint(
        parameter: ScoreLabels.threshold, value: self.profile.threshold, profileName: "Current"),
      ChartDataPoint(
        parameter: ScoreLabels.bodySignal, value: self.profile.somaticBias, profileName: "Current")
    ])

    // Limit comparisons based on performance mode
    let maxComparisons = self.performanceManager.performanceMode == .memory ? 1 : 3

    // Add comparison profiles data
    for (index, compProfile) in self.comparisonProfiles.prefix(maxComparisons).enumerated() {
      let profileName = "Comparison \(index + 1)"
      data.append(contentsOf: [
        ChartDataPoint(
          parameter: ScoreLabels.reactivity, value: compProfile.epsilon, profileName: profileName),
        ChartDataPoint(
          parameter: ScoreLabels.prioritisation, value: compProfile.precision, profileName: profileName),
        ChartDataPoint(
          parameter: ScoreLabels.threshold, value: compProfile.threshold, profileName: profileName),
        ChartDataPoint(
          parameter: ScoreLabels.bodySignal, value: compProfile.somaticBias, profileName: profileName)
      ])
    }

    return data
  }

  var body: some View {
    VStack(spacing: 0) {
      // Customization Toolbar
      self.customizationToolbar
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color.gray.opacity(0.05))
        .memoryEfficient()

      // Performance optimization: Use TabView with lazy loading
      TabView {
        // Default Chart Style (based on user preference)
        lazyLoad(data: self.defaultChartStyle) { _ in
          self.defaultChartView
            .tabItem {
              Label(self.defaultChartStyleName, systemImage: self.defaultChartStyleIcon)
            }
        }

        // Radar Chart Tab
        lazyLoad(data: "radar") { _ in
          self.radarChartView
            .tabItem {
              Label("Radar", systemImage: "circle.hexagonpath")
            }
        }

        // 3D Visualization
        self.chart3DView
          .tabItem {
            Label("3D View", systemImage: "cube")
          }

        // Comparison Matrix
        self.comparisonMatrixView
          .tabItem {
            Label("Compare", systemImage: "square.grid.2x2")
          }
      }
      .padding()
    }
    .platformNavigationTitle("Profile Analytics")
  }

  // MARK: - Customization Toolbar

  private var customizationToolbar: some View {
    VStack(spacing: 12) {
      // Chart Style Selector
      HStack {
        Text("Chart Style:")
          .font(.caption)
          .foregroundColor(.secondary)

        Picker("Style", selection: self.$defaultChartStyle) {
          ForEach(ChartStyle.allCases, id: \.self) { style in
            Text(style.rawValue.capitalized).tag(style)
          }
        }
        .pickerStyle(.segmented)
      }

      // Options Row
      HStack(spacing: 20) {
        // Show Data Points Toggle
        Toggle("Data Points", isOn: self.$showDataPoints)
          .toggleStyle(.switch)

        // Show Values on Bars Toggle
        Toggle("Values", isOn: self.$showValuesOnBars)
          .toggleStyle(.switch)

      }
      .font(.caption)

      // Advanced Options Row
      HStack(spacing: 20) {
        // Normalize Values Toggle
        Toggle("Normalize", isOn: self.$normalizeValues)
          .toggleStyle(.switch)

        // Show Differences Only Toggle
        Toggle("Differences", isOn: self.$showDifferencesOnly)
          .toggleStyle(.switch)
      }
      .font(.caption)
    }
  }

  private var defaultChartView: some View {
    switch self.defaultChartStyle {
    case .radar:
      AnyView(self.radarChartView)
    case .bar:
      AnyView(self.barChartView)
    case .line:
      AnyView(self.lineChartView)
    case .area:
      AnyView(self.areaChartView)
    }
  }

  private var defaultChartStyleName: String {
    switch self.defaultChartStyle {
    case .radar: "Radar"
    case .bar: "Bar"
    case .line: "Line"
    case .area: "Area"
    }
  }

  private var defaultChartStyleIcon: String {
    switch self.defaultChartStyle {
    case .radar: "circle.hexagonpath"
    case .bar: "chart.bar"
    case .line: "chart.line.uptrend.xyaxis"
    case .area: "chart.area.stack"
    }
  }

  // MARK: - Additional Chart Views

  private var chart3DView: some View {
    VStack {
      Text("3D Profile Visualization")
        .font(.headline)
        .padding(.bottom)

      Chart(self.profileDataPoints) { point in
        PointMark(
          x: .value("Parameter", point.parameter),
          y: .value("Score", point.value)
        )
        .foregroundStyle(chartColors.first ?? .blue)
        .symbolSize(100)
        .symbol {
          Circle()
            .fill(self.colorForParameter(point.parameter))
            .frame(width: 10, height: 10)
            .shadow(radius: 3)
        }
      }
      .chartYScale(domain: 0...100)
      .chartLegend(.hidden)
      .chartXAxis {
        AxisMarks(preset: .aligned) { _ in
          AxisValueLabel()
          if showChartGrid {
            AxisGridLine()
          }
        }
      }
      .chartYAxis {
        AxisMarks(preset: .aligned) { _ in
          AxisValueLabel()
          if showChartGrid {
            AxisGridLine()
          }
        }
      }
      .animation(chartAnimation, value: profile)
      .frame(height: 300)
      .padding()
      .background(
        RoundedRectangle(cornerRadius: 12)
          .fill(Color.secondary.opacity(0.2))
          .shadow(radius: 5)
      )
      .padding()

      Spacer()

      VStack(alignment: .leading) {
        Text("3D Visualization")
          .font(.headline)
          .padding(.bottom, 4)

        Text(
          "Each point shows a self-report score on the same display scale."
        )
        .font(.caption)
        .foregroundColor(.secondary)
      }
      .padding()
    }
  }

  private var comparisonMatrixView: some View {
    let comparisonHeight = 200 + CGFloat(self.comparisonProfiles.count) * 40
    let effectiveComparisonData =
      self.showDifferencesOnly
      ? self.filterDifferencesOnly(self.comparisonData) : self.comparisonData

    return VStack {
      Text("Profile Comparison")
        .font(.headline)
        .padding(.bottom)

      Chart(effectiveComparisonData) { dataPoint in
        RectangleMark(
          x: .value("Parameter", dataPoint.parameter),
          y: .value("Profile", dataPoint.profileName),
          width: .ratio(0.8),
          height: .ratio(0.8)
        )
        .foregroundStyle(
          by: .value("Value", self.normalizeValues ? dataPoint.value / 100.0 : dataPoint.value)
        )
        .cornerRadius(4)
      }
      .chartXAxis {
        AxisMarks(position: .bottom) { _ in
          AxisValueLabel()
          if self.showChartGrid {
            AxisGridLine()
          }
        }
      }
      .chartYAxis {
        AxisMarks(preset: .aligned, position: .leading) { _ in
          AxisValueLabel()
        }
      }
      .foregroundStyle(
        LinearGradient(
          colors: self.chartColorScheme == "monochrome"
            ? [Color.gray, Color.gray.opacity(0.5)]
            : [Color.red, Color.yellow, Color.green],
          startPoint: .bottom,
          endPoint: .top
        )
      )
      .animation(chartAnimation, value: effectiveComparisonData)
      .frame(height: comparisonHeight)
      .padding()

      Text("Comparison shows your current profile against up to 3 other profiles")
        .font(.caption)
        .foregroundColor(.secondary)
        .padding()
    }
  }

  // MARK: - Helper Methods

  private func filterDifferencesOnly(_ data: [ChartDataPoint]) -> [ChartDataPoint] {
    guard !data.isEmpty else { return data }

    // Group data by parameter
    let groupedData = Dictionary(grouping: data) { $0.parameter }
    var filteredData: [ChartDataPoint] = []

    for (_, points) in groupedData {
      guard points.count >= 2 else {
        filteredData.append(contentsOf: points)
        continue
      }

      let values = points.map(\.value)
      guard let maxValue = values.max(), let minValue = values.min() else { continue }
      let range = maxValue - minValue

      // Only include parameters with significant differences (> 20% difference)
      if range > 20.0 {
        filteredData.append(contentsOf: points)
      }
    }

    return filteredData
  }

  internal func colorForParameter(_ parameter: String) -> Color {
    let baseColor = Color.baseColorForParameter(parameter)
    return Color.applyColorScheme(to: baseColor, scheme: self.chartColorScheme)
  }

  // Self-report scores have no calibrated mapping to illustrative or model states.
}
