# Production readiness and audit TODO

### Current blockers and decisions

- [ ] **P0 • Finalize and sign release artifacts.** The app has a valid macOS bundle with signing and notarization infrastructure in place. `.github/workflows/release.yml` and `build_and_notarize.sh` are configured for release builds. The release gate still requires four human approval signatures in `contracts/ssot-approvals.json`. Obtain approvals from: scientific review, independent review, privacy review, and release owner. Once approvals are in place, trigger a signed build, verify the artifact matches expectations and push to App Store or direct distribution.

- [ ] **P0 • Reconcile the bundle license and legal notices.** `LICENSE` (MIT) exists but `Info.plist:25–26` claims all rights reserved. `NOTICE.md` provides scientific attribution. Confirm that MIT is the intended license, update `Info.plist` to match, and ensure all third-party dependencies are properly licensed and attributed.

- [ ] **P0 • Decide on distribution channel and verify signing.** The app can be signed for Mac App Store, direct distribution (ad hoc) or both. Confirm which channel is intended, verify the signing certificate is valid, and test installation and execution on a clean macOS system before marking as production-ready.

- [ ] **P1 • Complete UI/UX polish and design system.** Recent commits indicate ongoing design work. Ensure all views use consistent typography, spacing, colors and interaction patterns. `APGI-MacOS-Design-Guide.md` documents the design system; verify it matches implementation and covers macOS-specific behaviors (window sizing, menu structure, keyboard shortcuts).

- [ ] **P1 • Research enrollment and account binding.** `APGI-Explorer/Core/ResearchWorkflow.swift` and `Services/Research/` contain research state management. Research mode is disabled in this build. When enabled, confirm account lifecycle (sign-up, sign-in, sign-out), session persistence, withdrawal requests and data deletion comply with the consent and privacy review.

- [ ] **P1 • Validate backup restore and partial failure semantics.** `FileStorageManager.swift` handles backup/restore in one Core Data save. Interruptions could leave a partial state. Define rollback vs. partial recovery behavior and test interruption scenarios (force quit, power loss).

- [ ] **P1 • Define and test import compatibility matrix.** Different import paths (plain profile vs. wrapped report) produce different JSON shapes. Document which formats are importable, which metadata is preserved, and how duplicates or version mismatches are handled.

- [ ] **P1 • Audit and lock down localization.** `.gitignore:82` ignores local language bundles. The active English text is in source; translations for other languages are out of scope for this release. Decide: include only English or finalize translations before shipping.

- [ ] **P1 • Replace placeholder UI tests with real user flows.** `APGI-ExplorerUITests/` currently has stubs. Write tests that cover: clean onboarding, complete quiz, save profile, comparison, export and deletion. Run on both macOS and iOS simulator.

- [ ] **P2 • Remove dead code and unused resources.** Recent deletions removed `DataStore.swift`, `FileOperationRecoveryManager.swift`, `PsychologicalStateModels.swift`, `QuizReliability.swift`, `ScreenshotAutomation.swift` and `ScreenshotProductionEngine.swift`. Confirm `AdaptiveLayoutSystem.swift:288`, `PerformanceManager.swift:454–460` and `APGI-Explorer-iOS/` examples are no longer needed before final cleanup.

- [ ] **P2 • Resolve Swift formatting drift.** `.swiftformat` files at workspace and project levels disagree on style. Choose one canonical format and apply it consistently across all handwritten Swift files.

- [ ] **P2 • Verify test coverage for new validation profile.** `contracts/ssot-compliance.json` and `SSOTComplianceTests.swift` add validation checks. Ensure all checks pass in CI and locally. The APGI-VAL-SPEC-1.2 conformance register is in place; validate against it.

## P0 — release and privacy (baseline from 2026-12-02)

- [ ] **Verify deletion across every persistence and UI lifecycle** — The action now deletes profiles and journals in one Core Data save, the stored draft, app-named backups, secure data and crash reports. Focused tests exist but do not prove all multi-window races, failure injection or interactive deletion. Backup ownership is inferred from app filename convention; confirm acceptable or migrate to app-specific directory.

- [ ] **Verify a signed release and real user flows** — Verify effective signed sandbox entitlements, clean installation, migration, import/export, backup and deletion, plus interactive accessibility on supported macOS.

- [ ] **Confirm supported macOS versions and CI SDK** — The app targets macOS 27.0. Confirm the product's intended minimum and that the hosted runner has a compatible SDK.

## P1 — reliability and release dependencies (baseline from 2026-12-02)

- [ ] **Finish persistence failure-path review** — Profile fetch failures now propagate. Auto-save errors exposed on manager. Directory creation errors propagate. Durable backup/export operations refuse the temporary-directory fallback. Verify that every relevant UI observes `ProfileManager.error`.

- [ ] **Research retention and withdrawal** — Research credentials and outbox use separate stores. Decide local deletion, withdrawal, server retention and disclosure semantics before enabling research.

- [ ] **Verify external release dependencies** — Current server behavior, branch protection, distribution accounts and approval status were not checked. Historical results are not proof of current state.

- [ ] **Resolve remaining formatting drift** — SwiftLint passes without cache. SwiftFormat previously reported 162 of 166 files needing formatting. Decide and apply remaining formatting in reviewable batches.

## P2 — remaining audit and decisions (baseline from 2026-12-02)

- [ ] **Complete the full end-to-end audit** — Systematically read maintained source and review call sites, dependencies and workflows. Verify suspected dead code before removing it. Profile representative workloads.

- [ ] **Reconcile all documentation** — Historical audit sections are snapshots. Review all current claims against code and actual release evidence.

- [ ] **Assess the portable SHA-256 implementation** — No defect established. Evaluate a maintained alternative against platform support before changing.

- [ ] **Investigate Keychain performance test environment** — A prior full native run stalled at `testKeychainPerformance`. Re-run in interactive test environment with timeout.

---

## Development process notes

- **Commits tracked**: 30 recent commits reviewed (from `884a437` back to `9ec9fb8`). Design and validation work in active progress.
- **Uncommitted changes**: Many files modified in working tree; not all reflected in checklist above.
- **Next steps**: Pin the four approval signatures, verify signing pipeline, test installation on clean macOS, finalize design polish.

