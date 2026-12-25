import CoreData
import PDFKit
import SwiftUI
import XCTest
@testable import APGI_Explorer

@MainActor
final class SSOTComplianceTests: XCTestCase {
  func testIllustrationUnitsNeverImplyPrecisionIsSigmaAndPreserveSignedAdjustment() throws {
    let flow = try XCTUnwrap(PsychologicalState.exampleStates.first { $0.name == "Flow state" })
    let awe = try XCTUnwrap(PsychologicalState.exampleStates.first { $0.name == "Awe" })
    let anxiety = try XCTUnwrap(PsychologicalState.exampleStates.first { $0.name == "Anxiety" })
    let flowRows = StateParameterSummary.summaries(for: flow.parameters)
    XCTAssertTrue(flowRows[0].value.contains("95"))
    XCTAssertTrue(flowRows[0].value.contains("accuracy"))
    XCTAssertTrue(flowRows[1].value.contains("4"))
    XCTAssertTrue(flowRows[1].value.contains("illustration units"))
    XCTAssertFalse(flowRows[1].value.contains("σ"))
    XCTAssertTrue(flowRows[2].value.contains("-12.5"))
    XCTAssertTrue(StateParameterSummary.summaries(for: awe.parameters)[0].value.contains("σ"))
    XCTAssertTrue(StateParameterSummary.summaries(for: anxiety.parameters)[1].value.contains("4.5"))
    XCTAssertFalse(flow.hasComparableCoordinates(to: awe))
    XCTAssertEqual(flow.similarity(to: awe), 0)
    XCTAssertTrue(flow.displayDescription.hasPrefix("Unreviewed illustration:"))
  }

  func testAdditionalGroupScoresRetainThePinnedKeyAndDeclareTheirDirection() throws {
    let low = try APGIScorer().calculateRobustScore(answers: Dictionary(uniqueKeysWithValues: (1...35).map { ($0, 1) })).get()
    let high = try APGIScorer().calculateRobustScore(answers: Dictionary(uniqueKeysWithValues: (1...35).map { ($0, 4) })).get()
    XCTAssertEqual(low.temporalStability, 12.5)
    XCTAssertEqual(high.temporalStability, 87.5)
    XCTAssertEqual(high.environmentalFit, 87.5)
    XCTAssertTrue(ScientificProvenance.additionalGroupsNotice.contains("slower recovery"))
    XCTAssertTrue(ScientificProvenance.additionalGroupsNotice.contains("do not measure stability"))
  }

  private func profile(provenance: ResultProvenance? = nil) -> QuizProfile {
    QuizProfile(id: UUID(), name: "Source test", dateCreated: Date(), dateModified: Date(),
                results: ["epsilon": 38, "precision": 38, "threshold": 38, "somatic": 38],
                provenance: provenance)
  }

  func testCoreDataReadsLegacyAndRoundTripsOriginalProvenance() throws {
    let storage = PersistenceController(inMemory: true)
    XCTAssertNil(storage.lastError)
    let entity = ProfileEntity(context: storage.container.viewContext)
    let original = profile(provenance: .current)
    try entity.update(from: original)
    XCTAssertEqual(try entity.toQuizProfile(), original)
    entity.resultsData = try JSONEncoder().encode(original.results)
    let legacy = try entity.toQuizProfile()
    XCTAssertNil(legacy.provenance)
    XCTAssertEqual(legacy.results, original.results)
  }

  func testExportsSeparateUnknownOriginalProvenanceFromCurrentWriter() throws {
    let record = profile()
    let scores = QuizModel.calculateAPGIProfile(from: record.results)
    let export = ProfileExport(version: "3.0", timestamp: Date(), profile: record, apgiScores: scores)
    let json = try ResearchExportManager.shared.exportProfile(export, format: .json)
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let roundtrip = try decoder.decode(ProfileExport.self, from: json)
    XCTAssertNil(roundtrip.provenance.scoringSHA256)
    XCTAssertNil(roundtrip.provenance.ssotSHA256)
    XCTAssertEqual(roundtrip.exportWriter.scoringSHA256, ScientificSourcePins.scoringSHA256)
    XCTAssertEqual(roundtrip.exportWriter.ssotSHA256, ScientificSourcePins.ssotSHA256)
    for format in [ExportFormat.csv, .xml, .rData, .bibTeX, .endNote] {
      let data = try ResearchExportManager.shared.exportProfile(export, format: format)
      let text = try XCTUnwrap(String(data: data, encoding: .utf8))
      XCTAssertTrue(text.contains(ScientificSourcePins.ssotSHA256), format.rawValue)
      XCTAssertTrue(text.contains(ScientificSourcePins.scoringSHA256), format.rawValue)
      XCTAssertTrue(text.contains("unknown (legacy)"), format.rawValue)
    }
    let pdf = try ResearchExportManager.shared.exportProfile(export, format: .apa)
    let document = try XCTUnwrap(PDFDocument(data: pdf))
    XCTAssertGreaterThan(document.pageCount, 1)
    let text = try XCTUnwrap(document.string)
    XCTAssertTrue(text.contains("Original result provenance"))
    XCTAssertTrue(text.contains("Export writer provenance"))
    XCTAssertTrue(text.contains("ssot sha256"))
    XCTAssertTrue(text.contains("excluded from norms"))
    XCTAssertTrue(text.filter { !$0.isWhitespace }.contains(ScientificSourcePins.ssotSHA256))
    XCTAssertTrue(text.contains("No reliability estimate"))
    try pdf.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("apgi-ssot-provenance.pdf"))
  }

  func testStateComparisonRendersAtNarrowAndWideSizes() throws {
    let states = Array(PsychologicalState.exampleStates.prefix(3))
    let primary = try XCTUnwrap(states.first)
    for width in [CGFloat(480), 900] {
      let renderer = ImageRenderer(content: StateComparisonRadar(primary: primary, comparisons: Array(states.dropFirst()))
        .frame(width: width, height: 900).background(Color.white).environment(\.colorScheme, .light))
      let image = try XCTUnwrap(renderer.nsImage)
      let bitmap = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(image.tiffRepresentation)))
      let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
      try png.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("apgi-ssot-state-comparison-\(Int(width)).png"))
    }
  }

  func testIllustrationMapRendersAtNarrowAndWideSizes() throws {
    for width in [CGFloat(820), 1200] {
      // ImageRenderer deliberately omits native TextFields and ScrollViews. Host
      // the actual AppKit hierarchy so the narrow scroll layout is also visible.
      let hosting = NSHostingView(rootView: PsychologicalStatesVisualizationView()
        .frame(width: width, height: 800).background(Color.white).environment(\.colorScheme, .light))
      let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: width, height: 800),
                            styleMask: [.titled], backing: .buffered, defer: false)
      window.contentView = hosting
      hosting.layoutSubtreeIfNeeded()
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
      hosting.layoutSubtreeIfNeeded()
      let bitmap = try XCTUnwrap(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
      hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
      let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
      try png.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("apgi-ssot-map-\(Int(width)).png"))
      window.orderOut(nil)
    }
  }
}
