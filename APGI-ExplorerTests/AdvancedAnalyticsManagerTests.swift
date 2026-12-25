import XCTest

@testable import APGI_Explorer

@MainActor
final class AdvancedAnalyticsManagerTests: XCTestCase {
  // swiftlint:disable:next implicitly_unwrapped_optional
  var analyticsManager: AdvancedAnalyticsManager!

  override func setUpWithError() throws {
    continueAfterFailure = false
    self.analyticsManager = AdvancedAnalyticsManager()
  }

  override func tearDownWithError() throws {
    self.analyticsManager = nil
  }

  func testAdvancedAnalyticsManagerInitialization() {
    XCTAssertNotNil(self.analyticsManager)
    XCTAssertTrue(self.analyticsManager.trendData.isEmpty)
    XCTAssertTrue(self.analyticsManager.insights.isEmpty)
  }

  func testAnalyzeTrendsWithEmptyProfiles() async {
    await self.analyticsManager.analyzeTrends(for: [])

    XCTAssertTrue(self.analyticsManager.trendData.isEmpty)
    XCTAssertTrue(self.analyticsManager.insights.isEmpty)
  }

  func testShortHistoryUsesChronologicalNonoverlappingWindows() async throws {
    let earlier = QuizProfile(id: UUID(), name: "Older", dateCreated: .distantPast, dateModified: Date(), results: ["epsilon": 20])
    let later = QuizProfile(id: UUID(), name: "Newer", dateCreated: Date(), dateModified: Date(), results: ["epsilon": 45])
    await analyticsManager.analyzeTrends(for: [later, earlier])
    let trend = try XCTUnwrap(analyticsManager.trendData.first)
    XCTAssertEqual(trend.parameter, ScoreLabels.reactivity)
    XCTAssertEqual(trend.currentValue, 45)
    XCTAssertEqual(trend.dataPoints, [20, 45])
    XCTAssertEqual(trend.trendDirection, .increasing)
  }

  func testTrendDirectionDisplayNames() {
    XCTAssertEqual(TrendDirection.increasing.displayName, "Increasing")
    XCTAssertEqual(TrendDirection.decreasing.displayName, "Decreasing")
    XCTAssertEqual(TrendDirection.stable.displayName, "Stable")
  }

  func testInsightTypeDisplayNames() {
    XCTAssertEqual(InsightType.significantChange.displayName, "Significant Change")
    XCTAssertEqual(InsightType.moderateChange.displayName, "Moderate Change")
    XCTAssertEqual(InsightType.minimalChange.displayName, "Minimal Change")
  }

  func testInsightSeverityPriorities() {
    XCTAssertEqual(InsightSeverity.high.priority, 3)
    XCTAssertEqual(InsightSeverity.medium.priority, 2)
    XCTAssertEqual(InsightSeverity.low.priority, 1)
  }
}
