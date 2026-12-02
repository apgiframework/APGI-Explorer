# Production readiness and audit TODO

Updated 2026-12-02. **Provisional readiness: 48/100 for a public production release** (previously 35/100). The increase reflects the deletion, persistence and test improvements below. This is a judgment rather than a certification. The remaining privacy verification, release checks, licensing and incomplete audit prevent a higher score. Research and paid products remain disabled.

The previous audit was **not exhaustive**, and this follow-up does not complete its full-project review. The items below distinguish implemented fixes from work still required; no claim is made that all defects, dead code, dependency drift, security issues or performance problems have been found.

## P0 — release and privacy

- [ ] **Verify deletion across every persistence and UI lifecycle** — `APGI-Explorer/SettingsViews/DataPrivacySettingsView.swift:179`, `APGI-Explorer/PersistenceController.swift:270`, `APGI-Explorer/FileStorageManager.swift:229`, `APGI-Explorer/QuizView.swift:28`. The action now deletes profiles and personal questionnaire journals in one Core Data save, the stored draft, app-named backups, secure data and crash reports; it reports failures separately, fences pending saves/backups, and invalidates active questionnaire views. Exported files and settings remain by design. Focused tests cover Core Data deletion and rejection of saves during deletion, but do not prove process restart, all multi-window races, failure injection, backup timer races, or interactive deletion. Backup ownership is inferred from the app's timestamped filename convention in a shared folder; confirm that this is acceptable or migrate future backups to an app-specific directory.
- [ ] **Verify a signed release and real user flows** — `.github/workflows/ci.yml:99`, `.github/workflows/ci.yml:169`. Verify effective signed sandbox entitlements, clean installation, migration, import/export, backup and deletion, plus interactive accessibility on supported macOS. The UI-test run is informational in CI. The native unit run below was unsigned and omitted the previously stalled Keychain performance test.
- [ ] **Confirm supported macOS versions and CI SDK** — `APGI-Explorer.xcodeproj/project.pbxproj:459`, `.github/workflows/ci.yml:109`. The app targets macOS 27.0, while CI selects the latest stable Xcode. Confirm the product's intended minimum and that the hosted runner has a compatible SDK; do not silently lower the target without compatibility testing.
- [ ] **Choose and add a license** — `README.md:533`, `APGI-Explorer/Info.plist:27`. The README references MIT, there is no LICENSE file, and the app declares all rights reserved. The owner must establish the intended license and copyright terms.

## P1 — reliability and release dependencies

- [ ] **Finish persistence failure-path review** — `APGI-Explorer/ProfileManager.swift:271`, `APGI-Explorer/PersistenceController.swift:134`, `APGI-Explorer/FileStorageManager.swift:10`. Profile fetch failures now propagate instead of creating duplicates, auto-save errors are exposed on the manager, directory creation errors propagate, and durable backup/export operations refuse the temporary-directory fallback. Verify that every relevant UI observes `ProfileManager.error`, and test injected fetch, save, directory and cleanup failures. Other `try?` sites have not all been audited.
- [ ] **Research retention and withdrawal** — `APGI-Explorer/Services/Research/ResearchModel.swift:65`, `APGI-Explorer/Core/ScoreLabels.swift:33`. Research credentials and outbox use separate stores. Decide local deletion, withdrawal, server retention and disclosure semantics before enabling research; obtain consent/privacy approval and test against the real service. The personal-data action does not claim to erase research data or server-side records.
- [ ] **Verify external release dependencies** — `docs/EXPLORER_AUDIT.md:13`, `contracts/research-privacy-review.json:1`, `.github/required-checks.json:1`. Current server behavior, branch protection, distribution accounts and approval status were not checked during this follow-up. Historical results are not proof of current state.
- [ ] **Resolve remaining formatting drift** — `.swiftlint.yml:1`, `.swiftformat:1`. SwiftLint now reports no violations without cache; generated API sources remain excluded because generator gates check them, and two narrow suppressions document test-fixture structure. SwiftFormat previously reported 162 of 166 files needing formatting. Decide and apply remaining formatting in reviewable batches.

## P2 — remaining audit and decisions

- [ ] **Complete the full end-to-end audit** — `APGI-Explorer/`, `APGI-ExplorerTests/`, `Tests/`, `scripts/`, `contracts/`, `.github/`. Systematically read maintained source and review call sites, dependencies and workflows; verify suspected dead code and duplicated logic before removing it; profile representative workloads. A focused prior security review is not a complete security audit.
- [ ] **Reconcile all documentation** — `docs/EXPLORER_AUDIT.md:1`, `README.md:1`. Historical audit sections are snapshots and include superseded statements. Review all current claims against code and actual release evidence; this pass updated deletion descriptions only.
- [ ] **Assess the portable SHA-256 implementation** — `APGI-Explorer/Core/PortableSHA256.swift:1`, `Package.swift:1`. No defect was established. Evaluate a maintained alternative against platform support, dependency policy and existing protocol vectors before changing hash behavior.
- [ ] **Investigate Keychain performance test environment** — `APGI-ExplorerTests/PerformanceTests.swift:1`. A prior full native run stalled at `testKeychainPerformance`. Re-run it in a suitable interactive test environment with a timeout and establish whether the issue is environment-specific.

## Completed in this follow-up

- [x] Added single-save Core Data deletion of profiles and questionnaire journals, draft/default cleanup, timestamp-pattern backup cleanup, partial-failure reporting and active-session/save/backup fencing. Removed the unused incomplete `ProfileManager.deleteAllUserData` path. App settings and user-exported files remain, as the confirmation states.
- [x] Corrected swallowed profile-fetch and auto-save errors; removed silent directory-creation failures and prevented default backup/export storage from falling back to a temporary directory. The default export filename now uses the existing sanitized filename generator.
- [x] Removed broad JSON, CSV, PDF and PNG editor/owner declarations from the app property list because the app does not provide a general document-opening handler.
- [x] Corrected the affected privacy-policy and README deletion descriptions. Fixed SwiftLint error-level findings in handwritten files and excluded generated files, retaining the remaining warnings.

## Verification

- Portable Swift: 82 tests passed.
- Native macOS: 102 XCTest cases and one Swift Testing case passed, excluding `PerformanceTests.testKeychainPerformance`. The final focused storage and persistence run passed seven tests.
- Python: 35 tests run, four skipped, passed. Generated API, Explorer contract/configuration, Core Data model, validation profile, privacy draft and sealed contract checks passed. `git diff --check` passed.
- SwiftLint: `swiftlint lint --quiet --no-cache` passed without warnings. SwiftFormat was not mass-applied.
- Signed distribution, interactive UI and accessibility checks, live server checks and a complete security audit were not performed.

A daily automation was previously created to check for a newer, more capable model and request a fresh audit with a delta-only report when available. Its ability to identify and select such a model remains unverified.
