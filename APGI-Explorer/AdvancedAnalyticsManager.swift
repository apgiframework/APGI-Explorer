import Charts
import Combine
import SwiftUI

// MARK: - Advanced Analytics System

/// Descriptive comparisons of locally supplied profile summaries.
@MainActor
class AdvancedAnalyticsManager: ObservableObject {
  @Published var trendData: [TrendDataPoint] = []
  @Published var insights: [AnalyticsInsight] = []

  func analyzeTrends(for profiles: [QuizProfile]) async {
    let ordered = profiles.sorted { $0.dateCreated < $1.dateCreated }
    let result = performTrendAnalysis(profiles: ordered)
    trendData = result.trends
    insights = result.insights
  }

  private func performTrendAnalysis(profiles: [QuizProfile]) -> TrendAnalysisResult {
    var trends: [TrendDataPoint] = []
    var insights: [AnalyticsInsight] = []

    guard !profiles.isEmpty else {
      return TrendAnalysisResult(trends: [], insights: [])
    }

    // Analyze parameter trends over time
    let parameters: [KeyPath<QuizProfile, Double>] = [
      \.epsilon, \.precision, \.threshold, \.somaticBias
    ]
    let parameterNames = [
      ScoreLabels.reactivity,
      ScoreLabels.prioritisation,
      ScoreLabels.threshold,
      ScoreLabels.bodySignal
    ]

    for (index, parameter) in parameters.enumerated() {
      let trend = self.calculateTrend(for: parameter, in: profiles, name: parameterNames[index])
      trends.append(trend)

      // Generate insights based on trends
      let insight = self.generateInsight(for: parameterNames[index], trend: trend)
      insights.append(insight)
    }

    return TrendAnalysisResult(trends: trends, insights: insights)
  }

  private func calculateTrend(
    for parameter: KeyPath<QuizProfile, Double>,
    in profiles: [QuizProfile],
    name: String
  ) -> TrendDataPoint {
    let allData = profiles.map { $0[keyPath: parameter] }
    let count = Double(allData.count)
    let mean = allData.reduce(0, +) / count
    let variance = allData.reduce(0.0) { $0 + pow($1 - mean, 2) } / count
    let standardDeviation = sqrt(variance)

    // Calculate trend direction
    let window = min(10, max(1, allData.count / 2))
    let recentData = allData.suffix(window)
    let olderData = allData.prefix(window)
    let recentMean = recentData.reduce(0.0, +) / Double(max(1, recentData.count))
    let olderMean = olderData.reduce(0.0, +) / Double(max(1, olderData.count))

    let trendDirection: TrendDirection
    let trendStrength: Double

    if recentMean > olderMean {
      trendDirection = .increasing
      trendStrength = olderMean != 0 ? abs(recentMean - olderMean) / olderMean : 0
    } else if recentMean < olderMean {
      trendDirection = .decreasing
      trendStrength = olderMean != 0 ? abs(recentMean - olderMean) / olderMean : 0
    } else {
      trendDirection = .stable
      trendStrength = 0
    }

    return TrendDataPoint(
      parameter: name,
      currentValue: profiles.last?[keyPath: parameter] ?? 0,
      mean: mean,
      standardDeviation: standardDeviation,
      trendDirection: trendDirection,
      trendStrength: trendStrength,
      dataPoints: allData
    )
  }

  private func generateInsight(for parameterName: String, trend: TrendDataPoint) -> AnalyticsInsight {
    let insightType: InsightType
    let message: String
    let severity: InsightSeverity

    if trend.trendStrength > 0.2 {
      insightType = .significantChange
      severity = .high
    } else if trend.trendStrength > 0.1 {
      insightType = .moderateChange
      severity = .medium
    } else {
      insightType = .minimalChange
      severity = .low
    }
    if trend.dataPoints.count < 2 {
      message = "Save another profile to compare values for \(parameterName)."
    } else {
      message = "\(parameterName) • \(trend.trendDirection.displayName) across these saved answers."
    }

    return AnalyticsInsight(
      id: UUID(),
      type: insightType,
      parameter: parameterName,
      message: message,
      severity: severity,
      timestamp: Date(),
      trendData: trend
    )
  }

}

// MARK: - Data Models

struct TrendDataPoint: Identifiable {
  let id = UUID()
  let parameter: String
  let currentValue: Double
  let mean: Double
  let standardDeviation: Double
  let trendDirection: TrendDirection
  let trendStrength: Double
  let dataPoints: [Double]
}

enum TrendDirection {
  case increasing
  case decreasing
  case stable

  var displayName: String {
    switch self {
    case .increasing: "Increasing"
    case .decreasing: "Decreasing"
    case .stable: "Stable"
    }
  }

  var color: Color {
    switch self {
    case .increasing: .green
    case .decreasing: .red
    case .stable: .blue
    }
  }
}

struct AnalyticsInsight: Identifiable {
  let id: UUID
  let type: InsightType
  let parameter: String
  let message: String
  let severity: InsightSeverity
  let timestamp: Date
  let trendData: TrendDataPoint
}

enum InsightType {
  case significantChange
  case moderateChange
  case minimalChange
  case anomaly
  case improvement

  var displayName: String {
    switch self {
    case .significantChange: "Significant Change"
    case .moderateChange: "Moderate Change"
    case .minimalChange: "Minimal Change"
    case .anomaly: "Anomaly Detected"
    case .improvement: "Improvement"
    }
  }

  var icon: String {
    switch self {
    case .significantChange: "exclamationmark.triangle"
    case .moderateChange: "info.circle"
    case .minimalChange: "minus.circle"
    case .anomaly: "xmark.octagon"
    case .improvement: "arrow.up.circle"
    }
  }
}

enum InsightSeverity {
  case high
  case medium
  case low

  var color: Color {
    switch self {
    case .high: .red
    case .medium: .orange
    case .low: .green
    }
  }

  var priority: Int {
    switch self {
    case .high: 3
    case .medium: 2
    case .low: 1
    }
  }
}

struct TrendAnalysisResult {
  let trends: [TrendDataPoint]
  let insights: [AnalyticsInsight]
}

// MARK: - Advanced Analytics View

struct AdvancedAnalyticsView: View {
  @StateObject private var analyticsManager = AdvancedAnalyticsManager()
  @EnvironmentObject private var profileManager: ProfileManager

  @State private var selectedTimeframe: Timeframe = .all
  @State private var selectedParameter: String?

  var body: some View {
    NavigationView {
      ScrollView {
        LazyVStack(spacing: 20) {
          // Timeframe Selector
          self.timeframeSelector

          // Trend Overview
          self.trendOverviewSection

          // Insights Section
          self.insightsSection

          // Detailed Parameter Analysis
          if let selectedParameter {
            self.detailedParameterAnalysis(parameter: selectedParameter)
          }
        }
        .padding()
      }
      .navigationTitle("Advanced Analytics")
      .onAppear {
        self.loadAnalytics()
      }
    }
  }

  private var timeframeSelector: some View {
    Picker("Timeframe", selection: self.$selectedTimeframe) {
      ForEach(Timeframe.allCases) { timeframe in
        Text(timeframe.displayName).tag(timeframe)
      }
    }
    .pickerStyle(SegmentedPickerStyle())
    .onChange(of: self.selectedTimeframe) { _, _ in
      self.loadAnalytics()
    }
  }

  private var trendOverviewSection: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Trend Overview")
        .font(.headline)

      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 16) {
        ForEach(self.analyticsManager.trendData) { trend in
          TrendCard(trend: trend)
            .onTapGesture {
              self.selectedParameter = trend.parameter
            }
        }
      }
    }
  }

  private var insightsSection: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Insights")
        .font(.headline)

      let sortedInsights = self.analyticsManager.insights.sorted {
        $0.severity.priority > $1.severity.priority
      }

      ForEach(sortedInsights) { insight in
        InsightCard(insight: insight)
      }
    }
  }

  private func detailedParameterAnalysis(parameter: String) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text("Detailed Analysis: \(parameter)")
          .font(.headline)
        Spacer()
        Button("Close") {
          self.selectedParameter = nil
        }
      }

      if let trend = analyticsManager.trendData.first(where: { $0.parameter == parameter }) {
        ParameterDetailView(trend: trend)
      }
    }
    .padding()
    .background(Color.secondary.opacity(0.1))
    .cornerRadius(12)
  }

  private func loadAnalytics() {
    Task {
      let profiles = self.profileManager.profiles
      let start = selectedTimeframe.startDate
      await self.analyticsManager.analyzeTrends(for: profiles.filter { $0.dateCreated >= start })
    }
  }
}

// MARK: - Supporting Views

struct TrendCard: View {
  let trend: TrendDataPoint

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(self.trend.parameter)
        .font(.subheadline)
        .fontWeight(.semibold)

      Text("Current: \(String(format: "%.1f", self.trend.currentValue))")
        .font(.caption)

      HStack {
        Image(
          systemName: self.trend.trendDirection == .increasing
            ? "arrow.up" : self.trend.trendDirection == .decreasing ? "arrow.down" : "arrow.right"
        )
        .foregroundColor(self.trend.trendDirection.color)

        Text("\(self.trend.trendDirection.displayName)")
          .font(.caption)
          .foregroundColor(self.trend.trendDirection.color)
      }

      ProgressView(value: min(1, max(0, self.trend.trendStrength)), total: 1.0)
        .progressViewStyle(LinearProgressViewStyle(tint: self.trend.trendDirection.color))
    }
    .padding()
    .background(Color.clear)
    .cornerRadius(8)
    .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
  }
}

struct InsightCard: View {
  let insight: AnalyticsInsight

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Image(systemName: self.insight.type.icon)
          .foregroundColor(self.insight.severity.color)
        Text(self.insight.type.displayName)
          .font(.caption)
          .fontWeight(.semibold)
        Spacer()
        Circle()
          .fill(self.insight.severity.color)
          .frame(width: 8, height: 8)
      }

      Text(self.insight.message)
        .font(.body)
        .multilineTextAlignment(.leading)

      Text(self.insight.timestamp, style: .relative)
        .font(.caption)
        .foregroundColor(.secondary)
    }
    .padding()
    .background(Color.clear)
    .cornerRadius(8)
    .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
  }
}

struct ParameterDetailView: View {
  let trend: TrendDataPoint

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      // Chart showing trend over time
      Chart {
        ForEach(Array(self.trend.dataPoints.enumerated()), id: \.offset) { index, value in
          LineMark(
            x: .value("Index", index),
            y: .value("Value", value)
          )
          .foregroundStyle(Color.blue)
        }
      }
      .frame(height: 200)

      // Statistics
      VStack(alignment: .leading, spacing: 8) {
        Text("Statistics")
          .font(.subheadline)
          .fontWeight(.semibold)

        Text("Mean: \(String(format: "%.2f", self.trend.mean))")
        Text("Standard Deviation: \(String(format: "%.2f", self.trend.standardDeviation))")
        Text("Trend Strength: \(String(format: "%.2f", self.trend.trendStrength))")
      }
      .font(.caption)
    }
  }
}

// MARK: - Timeframe

enum Timeframe: CaseIterable, Identifiable {
  case week
  case month
  case quarter
  case year
  case all

  var startDate: Date {
    let now = Date()
    switch self {
    case .week: return Calendar.current.date(byAdding: .day, value: -7, to: now) ?? .distantPast
    case .month: return Calendar.current.date(byAdding: .month, value: -1, to: now) ?? .distantPast
    case .quarter: return Calendar.current.date(byAdding: .month, value: -3, to: now) ?? .distantPast
    case .year: return Calendar.current.date(byAdding: .year, value: -1, to: now) ?? .distantPast
    case .all: return .distantPast
    }
  }

  var id: String {
    switch self {
    case .week: "week"
    case .month: "month"
    case .quarter: "quarter"
    case .year: "year"
    case .all: "all"
    }
  }

  var displayName: String {
    switch self {
    case .week: "Week"
    case .month: "Month"
    case .quarter: "Quarter"
    case .year: "Year"
    case .all: "All Time"
    }
  }
}
