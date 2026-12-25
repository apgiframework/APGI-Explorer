import XCTest
@testable import ExplorerCore

final class WorkflowTests: XCTestCase {
  private let required: Set<String> = ["product_use", "research_participation"]
  private let all: Set<String> = ["product_use", "research_participation", "data_sharing", "recontact"]

  private struct Harness {
    let server: FakeResearchServer
    let workflow: ResearchWorkflow
    let store: InMemoryPendingEventStore
    let progress: ResearchProgressStoring
    let clock: Clock
  }

  private func make(enabled: Bool = true, server: FakeResearchServer? = nil, store: InMemoryPendingEventStore = InMemoryPendingEventStore(),
                    progress: ResearchProgressStoring = InMemoryProgressStore(), clock: Clock = Clock()) throws -> Harness {
    let server = try server ?? FakeResearchServer()
    let account = ResearchAccountClient(transport: server)
    let credentials = ResearchCredentialManager(store: InMemoryCredentialStore(), refresher: APIResearchTokenRefresher(account: account))
    let capability = ResearchCapability(isEnabled: enabled)
    let coordinator = UploadCoordinator(store: store, adapter: ExplorerResearchAdapter(transport: server), capability: capability,
                                        now: { clock.now }, authorization: { try await credentials.validAccessToken() })
    let workflow = ResearchWorkflow(client: ExplorerResearchClient(transport: server), account: account, credentials: credentials,
                                    coordinator: coordinator, progress: progress, capability: capability)
    return Harness(server: server, workflow: workflow, store: store, progress: progress, clock: clock)
  }

  private func enrolled(_ harness: Harness, accepted: Set<String>? = nil) async throws {
    _ = try await harness.workflow.prepare()
    try await harness.workflow.signIn(username: "u", password: "p")
    try await harness.workflow.enroll(accepted: accepted ?? all)
  }

  private func answerAll(_ harness: Harness, items: ClosedRange<Int> = 1...35) async throws {
    for item in items {
      try await harness.workflow.show(itemID: item)
      try await harness.workflow.answer(itemID: item, value: 1 + item % 4)
    }
  }

  func testFailedProgressSaveDoesNotPublishEnrollment() async throws {
    struct FailingStore: ResearchProgressStoring {
      func load() throws -> ResearchProgress? { nil }
      func save(_ progress: ResearchProgress) throws { throw CocoaError(.fileWriteNoPermission) }
      func clear() throws {}
    }
    let harness = try make(progress: FailingStore())
    do { try await enrolled(harness); XCTFail("An unsaved enrollment must fail") } catch {
      XCTAssertEqual((error as? CocoaError)?.code, .fileWriteNoPermission)
    }
    let isEnrolled = await harness.workflow.isEnrolled
    XCTAssertFalse(isEnrolled)
  }

  func testDisabledBuildTouchesNothing() async throws {
    let harness = try make(enabled: false)
    do { _ = try await harness.workflow.prepare(); XCTFail("Unexpected result in \(#function)") } catch { XCTAssertEqual(error as? ResearchContractError, .unavailable("Research is not enabled in this build.")) }
    do { try await harness.workflow.signIn(username: "u", password: "p"); XCTFail("Unexpected result in \(#function)") } catch {}
    do { try await harness.workflow.answer(itemID: 1, value: 1); XCTFail("Unexpected result in \(#function)") } catch {}
    XCTAssertTrue(harness.server.requests.isEmpty, "a disabled build must not contact the server")
    XCTAssertFalse(ExplorerBuildApproval.researchApproved)
    XCTAssertFalse(ResearchCapability.current(serverResearchEnabled: true).isEnabled)
  }

  func testPrepareVerifiesPinnedBankAndApprovedConsentTexts() async throws {
    let harness = try make()
    let prepared = try await harness.workflow.prepare()
    XCTAssertEqual(prepared.bank.sha256, ResearchPins.bankSHA256)
    XCTAssertEqual(prepared.requiredPurposes, required)
    XCTAssertEqual(prepared.consentTexts.count, 4)

    let wrong = try make()
    wrong.server.bankSHA256 = String(repeating: "0", count: 64)
    do { _ = try await wrong.workflow.prepare(); XCTFail("Unexpected result in \(#function)") } catch { XCTAssertEqual(error as? ResearchContractError, .hashMismatch) }

    let closed = try make()
    closed.server.researchEnabled = false
    do { _ = try await closed.workflow.prepare(); XCTFail("Unexpected result in \(#function)") } catch { guard case .unavailable? = error as? ResearchContractError else { return XCTFail("Unexpected result in \(#function)") } }
  }

  func testSignOutHidesAnswersAndResumeRechecksConsent() async throws {
    let harness = try make()
    try await enrolled(harness)
    try await answerAll(harness, items: 1...2)
    try await harness.workflow.signOut()
    let answers = await harness.workflow.answers
    XCTAssertTrue(answers.isEmpty)
    let client = ExplorerResearchClient(transport: harness.server)
    try await client.revokeConsent(participantID: "participant-1", purpose: "research_participation", token: "test")
    try await harness.workflow.signIn(username: "u", password: "p")
    do {
      try await harness.workflow.enroll(accepted: required)
      XCTFail("Revoked consent must block resume")
    } catch {
      XCTAssertEqual(error as? ResearchContractError, .requiredConsentMissing("research_participation"))
    }
    let resumed = await harness.workflow.isEnrolled
    XCTAssertFalse(resumed)
    XCTAssertNotNil(try harness.progress.load(), "A failed resume must not discard existing progress")
  }

  func testEnrolmentNeedsRequiredConsentsAndResumes() async throws {
    let harness = try make()
    _ = try await harness.workflow.prepare()
    try await harness.workflow.signIn(username: "u", password: "p")
    do { try await harness.workflow.enroll(accepted: ["product_use"]); XCTFail("Unexpected result in \(#function)") } catch {
      XCTAssertEqual(error as? ResearchContractError, .requiredConsentMissing("research_participation"))
    }
    XCTAssertEqual(harness.server.participantsCreated, 0, "no participant before required consent")
    try await harness.workflow.enroll(accepted: required)
    XCTAssertEqual(harness.server.granted, required, "optional purposes are not granted unless chosen")
    // A relaunch resumes the same participant and session.
    let again = try make(server: harness.server, store: harness.store, progress: harness.progress, clock: harness.clock)
    _ = try await again.workflow.prepare()
    try await again.workflow.signIn(username: "u", password: "p")
    try await again.workflow.enroll(accepted: required)
    XCTAssertEqual(harness.server.participantsCreated, 1)
    XCTAssertEqual(harness.server.sessionsCreated, 1)
  }

  /// S3-PR6-09 (simulated): offline answering, a lost acknowledgement, reconnect, exactly one stored copy.
  func testOfflineSessionUploadsExactlyOnceWithAllowlistedScores() async throws {
    let harness = try make()
    try await enrolled(harness)
    harness.server.online = false
    try await answerAll(harness)
    var pending = try await harness.workflow.pendingCount()
    XCTAssertEqual(pending, 35)
    var sync = await harness.workflow.sync()
    XCTAssertTrue(sync.failed)
    XCTAssertTrue(harness.server.storedSeqNos.isEmpty)
    do { _ = try await harness.workflow.finish(); XCTFail("must not finish with uploads pending") } catch {
      XCTAssertEqual(error as? ResearchContractError, .uploadsPending(35))
    }

    harness.server.online = true
    harness.server.dropNextUploadResponse = true       // server stores the batch, the ack is lost
    harness.clock.advance(10)
    sync = await harness.workflow.sync()
    XCTAssertTrue(sync.failed)
    XCTAssertEqual(harness.server.storedSeqNos.count, 35, "server stored the batch even though the ack was lost")
    pending = try await harness.workflow.pendingCount()
    XCTAssertEqual(pending, 35, "without an ack nothing is cleared locally")

    harness.clock.advance(3_600)
    sync = await harness.workflow.sync()
    XCTAssertEqual(sync.verified, 35)
    XCTAssertEqual(harness.server.storedSeqNos, Array(0..<35), "every event stored exactly once, in order")
    pending = try await harness.workflow.pendingCount()
    XCTAssertEqual(pending, 0)

    let scores = try await harness.workflow.finish()
    XCTAssertEqual(scores.map(\.label), ScoreLabels.approved)
    XCTAssertTrue(scores.allSatisfy { $0.value.isFinite && $0.value >= 12.5 && $0.value <= 87.5 })
    XCTAssertNil(try harness.progress.load(), "local progress is deleted after verified upload and result")
  }

  func testRelaunchResumesAnswersAndContinuesSequence() async throws {
    let harness = try make()
    try await enrolled(harness)
    try await answerAll(harness, items: 1...10)
    let relaunch = try make(server: harness.server, store: harness.store, progress: harness.progress, clock: harness.clock)
    _ = try await relaunch.workflow.prepare()
    try await relaunch.workflow.signIn(username: "u", password: "p")
    try await relaunch.workflow.enroll(accepted: required)
    let restored = await relaunch.workflow.answers
    XCTAssertEqual(restored.count, 10)
    try await relaunch.workflow.show(itemID: 11)
    try await relaunch.workflow.answer(itemID: 11, value: 3)
    _ = await relaunch.workflow.sync()
    XCTAssertEqual(harness.server.storedSeqNos, Array(0...10))
  }

  func testChangingAnAnswerJournalsALaterEventAndServerUsesLatest() async throws {
    let harness = try make()
    try await enrolled(harness)
    try await harness.workflow.show(itemID: 1)
    try await harness.workflow.answer(itemID: 1, value: 2)
    try await harness.workflow.answer(itemID: 1, value: 2)  // unchanged: no event
    try await harness.workflow.answer(itemID: 1, value: 4)
    _ = await harness.workflow.sync()
    XCTAssertEqual(harness.server.storedSeqNos, [0, 1])
  }

  func testIncompleteSessionCannotFinish() async throws {
    let harness = try make()
    try await enrolled(harness)
    try await answerAll(harness, items: 1...5)
    do { _ = try await harness.workflow.finish(); XCTFail("Unexpected result in \(#function)") } catch { XCTAssertEqual(error as? ResearchContractError, .incomplete) }
  }

  func testQuestionnaireRejectsItemsAndValuesOutsideTheBank() async throws {
    let harness = try make()
    try await enrolled(harness)
    do { try await harness.workflow.show(itemID: 99); XCTFail("Unexpected result in \(#function)") } catch { XCTAssertEqual(error as? ResearchContractError, .unknownItem(99)) }
    try await harness.workflow.show(itemID: 1)
    do { try await harness.workflow.answer(itemID: 1, value: 9); XCTFail("Unexpected result in \(#function)") } catch { XCTAssertEqual(error as? ResearchContractError, .invalidValue(9)) }
  }

  func testWithdrawalRevokesAndDeletesLocalData() async throws {
    let harness = try make()
    try await enrolled(harness)
    try await answerAll(harness, items: 1...3)
    try await harness.workflow.withdraw(purposes: ["research_participation"])
    XCTAssertTrue(harness.server.revoked.contains("research_participation"))
    XCTAssertNil(try harness.progress.load())
    let work = try await harness.store.sessionsWithWork()
    XCTAssertTrue(work.isEmpty)
    let enrolledAfter = await harness.workflow.isEnrolled
    XCTAssertFalse(enrolledAfter)
  }

  func testLegacyAndPersonalDataCanNeverEnterResearch() async throws {
    let harness = try make()
    for source in [ResearchImportSource.personalProfile, .legacyBackup] {
      XCTAssertThrowsError(try harness.workflow.importLegacy(source)) { XCTAssertEqual($0 as? ResearchContractError, .legacyImportBlocked) }
      XCTAssertFalse(ResearchImportGate.admits(source))
    }
    XCTAssertNoThrow(try harness.workflow.importLegacy(.serverBank))
  }

  func testScoreDecodingAcceptsOnlyAllowlistedFields() async throws {
    let allowlist = try ScoreAllowlist(response: try Fixture.json("score-allowlist"))
    let extra: APIJSONValue = .object(["scores": .object(["reported_attentional_threshold": .number(50), "interactions": .number(1)])])
    XCTAssertThrowsError(try allowlist.decode(scores: extra))
  }
}
