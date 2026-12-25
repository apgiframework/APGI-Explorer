import PDFKit
import SwiftUI
import XCTest
@testable import APGI_Explorer

@MainActor
final class RadarComparisonTests: XCTestCase {
  func testAllComparisonViewsUseStableRowsForIdenticalNames() {
    let first = QuizProfile(id: UUID(), name: "A", dateCreated: Date(), dateModified: Date(),
                            results: ["epsilon": 12, "precision": 33, "threshold": 77, "somatic": 87])
    let second = QuizProfile(id: UUID(), name: "A", dateCreated: Date(), dateModified: Date(),
                             results: ["epsilon": 90, "precision": 42, "threshold": 27, "somatic": 2])
    let rows = ComparisonScore.rows(first, second)
    XCTAssertEqual(rows.map(\.id), ScoreLabels.approved)
    XCTAssertEqual(rows.map(\.value1), [12, 33, 77, 87])
    XCTAssertEqual(rows.map(\.value2), [90, 42, 27, 2])
    XCTAssertEqual(rows.map(\.id), ComparisonScore.rows(second, first).map(\.id))
  }

  func testResultsRadarRadiusStaysFiniteAndNonnegative() {
    let cases: [(CGSize, CGFloat)] = [
      (CGSize(width: 0, height: 0), 0),
      (CGSize(width: 20, height: 80), 0),
      (CGSize(width: -10, height: 80), 0),
      (CGSize(width: CGFloat.infinity, height: 80), 0),
      (CGSize(width: 80, height: CGFloat.nan), 0),
      (CGSize(width: 200, height: 100), 30)
    ]
    for (size, expected) in cases {
      let radius = APGIRadarChart.radius(for: size)
      XCTAssertTrue(radius.isFinite)
      XCTAssertEqual(radius, expected)
    }
  }

  func testPDFContainsTheFreshlyRenderedComparison() throws {
    let renderer = ImageRenderer(content: Text("Comparison A and B").frame(width: 480, height: 240))
    let data = try XCTUnwrap(ProfileComparisonView.pdfData(using: renderer))
    let document = try XCTUnwrap(PDFDocument(data: data))
    XCTAssertEqual(document.pageCount, 1)
    XCTAssertEqual(document.page(at: 0)?.bounds(for: .mediaBox).size, CGSize(width: 480, height: 240))
    XCTAssertTrue(try XCTUnwrap(document.string).contains("Comparison A and B"))
  }

  func testCollapsedComparisonCanvasHasValidFrames() {
    for width in [CGFloat.zero, 10, -10, .nan, .infinity] {
      let geometry = RadarComparisonGeometry(size: CGSize(width: width, height: 90))
      for axis in 0..<4 {
        let frame = geometry.labelFrame(axis: axis)
        XCTAssertTrue(frame.size.width.isFinite && frame.size.width >= 0)
        XCTAssertTrue(frame.origin.x.isFinite)
      }
    }
  }

  func testZeroAndFullScoresShareTheGridCenterAndRadius() {
    let geometry = RadarComparisonGeometry(size: CGSize(width: 860, height: 344))
    for axis in 0..<4 {
      XCTAssertEqual(geometry.point(axis: axis, score: 0), geometry.center)
      let endpoint = geometry.point(axis: axis, score: 100)
      XCTAssertEqual(hypot(endpoint.x - geometry.center.x, endpoint.y - geometry.center.y), geometry.radius, accuracy: 0.001)
    }
  }

  func testMarksAndLabelsFitInsideNarrowAndWideCanvases() {
    for width in [CGFloat(480), 660, 860, 1160] {
      let geometry = RadarComparisonGeometry(size: CGSize(width: width, height: 344))
      let canvas = CGRect(origin: .zero, size: geometry.size)
      for axis in 0..<4 {
        XCTAssertTrue(canvas.contains(geometry.labelFrame(axis: axis)))
        for score in [-20.0, 0, 50, 100, 200] {
          XCTAssertTrue(canvas.contains(geometry.point(axis: axis, score: score)))
        }
      }
    }
  }

  func testRenderComparisonAtTwoWidths() throws {
    let first = QuizProfile(id: UUID(), name: "Dima", dateCreated: Date(), dateModified: Date(),
                            results: ["epsilon": 15, "precision": 10, "threshold": 12, "somatic": 14])
    let second = QuizProfile(id: UUID(), name: "Mike", dateCreated: Date(), dateModified: Date(),
                             results: ["epsilon": 40, "precision": 55, "threshold": 50, "somatic": 60])
    for width in [CGFloat(560), 900] {
      let renderer = ImageRenderer(content:
        RadarComparisonChart(profile1: first, profile2: second)
          .frame(width: width, height: 420)
          .background(Color.white)
          .environment(\.colorScheme, .light))
      let image = try XCTUnwrap(renderer.nsImage)
      let tiff = try XCTUnwrap(image.tiffRepresentation)
      let bitmap = try XCTUnwrap(NSBitmapImageRep(data: tiff))
      let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
      XCTAssertFalse(png.isEmpty)
      XCTAssertEqual(image.size.width, width, accuracy: 1)
      XCTAssertEqual(image.size.height, 420, accuracy: 1)
    }
  }
}
