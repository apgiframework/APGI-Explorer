# APGI Explorer

**APGI Explorer** is an iOS and macOS self-report questionnaire app that helps users reflect on how they describe their own cognitive and emotional processing styles, using the APGI framework's vocabulary.

[App overview](#app-overview) · [Assessment](#core-assessment-system) · [Architecture](#technical-architecture) · [Privacy](#privacy--data-security) · [Build and verify](#build-and-verify) · [Export](#data-management--export) · [SSOT v1.2](#apgi-ssot-v12) · [License](#license--legal)

## How this repo relates to the other APGI repositories

- **[apgi-framework](https://github.com/apgiframework/apgi-framework):** the companion code for the four APGI papers, including their figure and simulation scripts.
- **[apgi-implementation](https://github.com/apgiframework/apgi-implementation):** the reference implementation of the APGI v1.2 core, with the computation engine and the identifiability and recovery gates.
- **[apgi-lean](https://github.com/apgiframework/apgi-lean):** the registry, the Lean proofs and the verification routines.
- **[apgi-validation](https://github.com/apgiframework/apgi-validation):** the application layer: the registered protocol bundle, the validation and falsification protocols and the K-gate pipeline.
- **[apgi-api](https://github.com/apgiframework/apgi-api):** the hosted REST API at `api.apgiframework.com` for the research pilot: consent, battery ingestion, scoring and norms.
- **[apgi-system](https://github.com/apgiframework/apgi-system):** the testing, simulation and analysis platform, with a desktop GUI, a REST API server and a Python API.
- **[apgi-research](https://github.com/apgiframework/apgi-research):** the desktop platform for paradigm simulations and human-supervised parameter tuning.
- **[apgi-hardware](https://github.com/apgiframework/apgi-hardware):** the v1.2 core on an Arduino UNO Q, with hardware-in-the-loop apps and a verification bench.
- **[APGI-Appendix](https://github.com/apgiframework/APGI-Appendix):** an iOS and macOS reference and learning app with a glossary, a bibliography and an illustrative simulator.
- **APGI-Explorer (this repository):** an iOS and macOS self-report questionnaire app.

![APGI Profile: the results screen shows an exploratory grouping and four descriptive score labels on a radar chart](docs/images/profile-results.png)

*The results screen. Summaries describe the answers you gave; they are exploratory, have not been validated as measures of cognitive or psychological traits, and are not a diagnosis.*

## Application Purpose

APGI-Explorer implements an **exploratory self-report questionnaire**. It is not a validated psychological measure, a diagnostic instrument, a scientific model, or a source of population norms. It:

- Administers a 35-question questionnaire (a fixed item set; items are not selected adaptively)
- summarizes answers on four described groups (internal symbols ε, π, θₜ, β) plus three further item groups
- Places answers in one of 8 exploratory groupings, each with a descriptive name
- Provides interactive visualization and state exploration
- Generates reports and descriptive summaries of your own answers
- Offers a responsive experience with window-size constraints and managed windows

Personal mode uses the 35 bundled questions and stays local. `APGIScorer` is the local instrument scoring key. Items 7 and 9 are nominal choices and do not contribute to numeric averages. All 35 valid item responses are required for a result.

The app requests public release metadata from **https://api.apgiframework.com/v1/meta** on launch. Requests contain no questionnaire answers or participant credentials. Network and HTTP errors do not interrupt personal mode. API metadata does not enable paid products or research participation in this release; no API status or manual connection-check control is shown in Settings.

- Website: https://apgiframework.com
- API: https://api.apgiframework.com
- Source: https://github.com/apgiframework/APGI-Explorer
- Analysis mode: `exploratory`, excluded from norms

## Core Assessment System

### APGI Parameters

The app summarizes answers on four described groups. The Greek symbols are internal identifiers; the app shows descriptive labels.

1. **ε, shown as "Reported reactivity to the unexpected"**: how strongly you report reacting to unexpected events and changes
2. **π, shown as "Reported information prioritization"**: how you report prioritizing different sources of information
3. **θₜ, shown as "Reported attentional threshold"**: how you report your attentional focus and awareness
4. **β, shown as "Reported body-signal attention"**: how much attention you report giving to bodily signals

These are descriptions of answers, not measurements of traits. The original construct names were retired from the interface so that no value is presented as a measured psychological quantity.

### Assessment Features

- **35 questions** across 7 item groups of five. They are not validated; the exploratory status is stated in the results screen.
- **Equal-weight scoring**: each group is the mean of its ordinal items on a 12.5, 37.5, 62.5, 87.5 display scale. There is no reliability weighting, no invented confidence interval, and no cross-group adjustment; changing one group's answers leaves the others unchanged.
- **Real-time progress tracking** with visual feedback during the questionnaire (no score is shown while answering)
- **Response validation**: unknown question IDs, responses outside 1–4 and incomplete item sets produce an explicit invalid result rather than a number
- **No confidence score**: response patterns carry no confidence score, because none is supported by evidence

### Profile Types

The app places answers in one of 8 exploratory groupings. Each is described only as a pattern of responses and carries the note "An exploratory grouping of self-reported answers, not a validated personality type." Displayed names (with the internal identifier in parentheses):

1. **Reactivity and body attention** (`sensitiveIntegrator`)
2. **Information focus and attention** (`analyticalGuard`)
3. **Mixed responses** (`adaptiveBalancer`)
4. **Reactivity and open attention** (`openExplorer`)
5. **Lower reactivity and attention focus** (`contemplativeAnchor`)
6. **Body attention** (`somaticNavigator`)
7. **Information and attention focus** (`cognitiveArchitect`)
8. **Reactivity and interaction** (`dynamicResponder`)

The interface shows no personality-style names, strengths, challenges or per-grouping color descriptions; the personality names remain only as internal identifiers.

## Technical Architecture

### Key Components

- **APGIScorer** (in `Core/`): Instrument scoring key returning `Result<APGIProfile, ScoringError>`; equal-weight item means, no reliability weighting
- **ProfileManager**: Manages user profiles, comparisons, and data persistence
- **StateModel**: Handles roughly 50 illustrative psychological states and transitions (reference visuals, not self-report)
- **ThemeManager**: Theming with debounced changes
- **FileStorageManager**: Backup and export of profiles
- **WindowManager**: Window management with minimum sizes
- **ResearchExportManager**: Export system listing 13 formats (see [Data Management & Export](#data-management--export) for which are implemented)
- **AdvancedAnalyticsManager**: Local analytics helpers; it makes no forecasts
- **AccessibilityManager**: Accessibility support and monitoring
- **ScreenshotAutomation**: Debug-only macOS prototype (see `Screenshots.md`)
- **ContextualHelpManager**: In-app contextual help
- **PerformanceManager**: Performance monitoring
- **SecurityManager**: Keychain-backed storage of small secrets and values; it does not add an encryption layer to Core Data
- **CloudSyncManager**: **Not implemented.** There is no cloud synchronization or cloud backup in this app.
- **Core (portable module)**: Foundation-only code compiled into the app and built separately by `Package.swift` for CI: API operation catalog and transport, canonical hashing, the research outbox, upload coordinator, credentials, and the research workflow. All research code is disabled in this build.
- **Contract and CI hardening**: Generated API catalog covering all 121 pinned operations, centralized score labels, language-policy checks, pinned secret scanning
- **ProfileEntity**: Core Data model for user profiles with score values
- **QuizSession**: Tracks assessment progress and responses (per-item value, previous value, sequence and monotonic latency)
- **PendingEvent**: Research upload outbox entity (inactive while research is disabled)
- **PsychologicalState**: roughly 50 illustrative states with metadata
- **ExportModels**: Export format definitions (JSON, CSV, PDF, PNG and others; see [Data Management & Export](#data-management--export))

## User Interface & Experience

The app uses a TabView with 5 main sections:

1. **Quiz** (`QuizView`): start or resume the questionnaire
2. **States** (`PsychologicalStatesView`): interactive state exploration
3. **Visualization** (`PsychologicalStatesVisualizationView`): charts and graphs
4. **Compare** (`ProfileComparisonView`): profile comparison tools
5. **Settings** (`SettingsView`): app configuration

### Features

- **QuizView**: Interactive assessment with progress tracking and handoff support (Handoff carries a session ID only)
- **ResultsView**: Profile results with descriptive summaries and a radar chart (see the image above)
- **EnhancedProfileChart**: Radar charts with customization options
- **OnboardingView**: Interactive tutorial with transitions
- **Responsive Window Management**: Default sizes are 1000×700 for the main and comparison windows and 1200×800 for the state explorer. Settings has a 720×560 minimum.
- **Smooth Animations**: Transitions with opacity and scale effects
- **Theme System**: Theme switching with animations and debouncing
- **Visual Polish**: Reduced artifacts during theme transitions
- **Performance**: Rendering tuned for interactions; no response-time figure is verified by CI
- **Advanced Accessibility**: VoiceOver labels, Dynamic Type and keyboard navigation in the main views
- **Contextual Help**: In-app help with contextual guidance
- **Adaptive Layout System**: Responsive layout for various window sizes
- **Loading Overlays**: Loading states and transitions

## Platform-Specific Features (macOS)

### Native macOS Integration

- **Menu Bar Integration**: Quick access to key features and settings
- **Window Management**: Multiple windows with cascade, tile, and side-by-side arrangements
- **Keyboard Navigation**: On macOS, ⌘1 opens State Explorer and ⌘2 opens Profile Comparison. Use ⇧⌘I to import, ⌘E to export, ⇧⌘B to back up, and ⌘D to duplicate the active profile.
- **File Integration**: Import and export through user-selected files (the app is sandboxed and no longer has blanket Downloads or Pictures access)
- **System Notifications**: Native notification support; permission is requested only from Settings, never at launch

### Handoff & Continuity

- **Handoff Support**: Handoff carries only a **session ID**. Continuing an assessment on another device is **not** supported because answers are not transferred.
- **User Activity**: State preservation for app switching; the resumable draft stays local
- **Universal Links**: **Not implemented.** No associated-domains deep linking is configured.

### System Services

- **Share Sheet Integration**: Native macOS sharing for exports
- **Services Menu**: **Not implemented.**
- **Spotlight Integration**: **Intentionally removed.** Scores are never indexed in Spotlight, and any legacy entries written by older versions are purged at launch.

## Data Management & Export

### Core Data Integration

- **PersistenceController**: Shared Core Data stack with lightweight automatic migration
- **Profile Storage**: Local storage with optional backup automation
- **Data Integrity**: Validation and error-recovery mechanisms
- **Performance**: Lazy loading and efficient data structures

Answer values, changes, sequence numbers and monotonic latencies are stored in local Core Data `QuizSession.jsonData`. UserDefaults retains the resumable draft. Completed histories remain local. Saved aggregate results are displayed directly, without fabricating answers; older aggregate-only profiles cannot recover missing item histories.

### Export Capabilities

- **JSON**: Profile data with metadata
- **CSV**: Tabular data for spreadsheet analysis
- **PDF**: Formatted report (real PDF output)
- **PNG**: Chart exports for sharing on macOS
- **Research Formats**: R (written as a `.R` script, not a binary `.RData`) and Excel (`.xlsx`) are written. **SPSS (`.sav`) and Stata (`.dta`) writers are not implemented**; they reject export and are not selectable.
- **Academic Formats**: APA and MLA formatted reports
- **Bibliography Formats**: BibTeX and EndNote citation formats
- **XML**: Structured data exchange format with escaped content
- **Export Manager**: One export system listing 13 formats
- **Research-Grade Outputs**: Descriptive, self-report-labeled exports. They carry the instrument ID and the exploratory, excluded-from-norms status.

### Backup System

- **Backups**: On macOS, run a backup manually or schedule daily, weekly or monthly backups while the app is open.
- **Retention Policies**: A retention-period validator exists, but no retention setting is exposed in the interface yet
- **Import/Export**: Settings backup and restore
- **Data Privacy**: All data stored locally. There is no separate app-level encryption layer; at-rest protection relies on the macOS sandbox and FileVault.

## Settings & Customization

### Settings Categories

The iOS target has four settings categories. macOS adds two more.

1. **General** offers the API connection check and, on macOS, tooltips. Research stays hidden in this build.
2. **Appearance** sets the theme and font size.
3. **Charts** remembers the comparison mode and controls the radar grid in Compare and Results.
4. **Privacy** controls local crash reports and questionnaire data deletion. On macOS it also offers personal data export.
5. **Export & Backup** on macOS handles manual and scheduled backups and backup import.
6. **Notifications** on macOS controls notification permission and automatic backup failure alerts.

## Privacy & Data Security

### Data Collection Principles

- **Local Storage**: Assessment data is stored locally on the device with Core Data. Personal answers are never included in network requests.
- **Usage analytics** are disabled in this release. The local event logger accepts only fixed event names and sends nothing over the network.
- **No Personal Data**: No personal information is collected without explicit consent. Research enrollment, which would collect pseudonymous answers, is disabled in this build.
- **Data Minimization**: Only data needed for app functionality is kept

### Privacy Features

- **Encryption**: There is no separate encryption layer over stored profiles; protection comes from the macOS sandbox and FileVault. Small secrets use the Keychain (device-local, `ThisDeviceOnly` for research credentials).
- **Granular Permissions**: Separate controls for local exception reports and notifications
- **Data Export**: Export in standard formats (JSON, CSV, PDF)
- **Data Deletion**: Settings deletes saved profiles, questionnaire sessions, app-created backups, secure data and crash reports. Exported files and app settings remain.
- **Privacy Controls**: Consent toggles and local questionnaire deletion in Settings → Privacy; data retention periods are not yet configurable
- **Regulatory status**: No GDPR or CCPA compliance certification is claimed. Research consent (four versioned purposes served by the API) is built but disabled and awaits approved consent texts.

### Security Measures

- **App Sandbox**: Restricted system access; only user-selected file read/write and outgoing network connections are granted
- **Hardened Runtime**: Enabled
- **Code Signing**: Verified app integrity for distribution builds
- **Redirects refused**: API sessions reject HTTP redirects so credentials cannot be forwarded elsewhere
- **Secret scanning**: Checksum-pinned Gitleaks runs in CI with redacted output

## Research Mode, API & Verification

Research mode and all five StoreKit products remain **disabled**. Paid products require both the remote Boolean `validation_results` and explicit approval compiled into the build (`ExplorerBuildApproval`, false). Research requires the build approval (false) **and** a server flag that also needs a configured study and battery and approved consent texts.

The research workflow is implemented and tested in the portable Core: it verifies the server item bank against a pinned hash, validates four-purpose consent texts, enrols, records answers in a durable outbox, uploads in order with exponential backoff, deletes local copies only after a `server_verified` acknowledgement, and shows only allow-listed scores. Tokens use a separate device-local Keychain store. The SwiftUI screens exist but have not been compiled or exercised in a native build. No personal or legacy data can enter a research upload path. See [the verification summary](docs/SSOT_RELEASE.md) for evidence, coverage and what remains.

### Build and verify

```sh
python3 scripts/generate_api_client.py --check
(cd scripts && python3 -m unittest test_api_generation test_language_policy)
python3 scripts/check_explorer_contracts.py
GITLEAKS="$(scripts/install_gitleaks.sh /tmp/gitleaks)" python3 scripts/test_secret_scan.py
swift test        # portable core only; does not build the macOS app
xcodebuild test -project APGI-Explorer.xcodeproj -scheme APGI-Explorer \
  -destination 'platform=macOS' -derivedDataPath DerivedData \
  CODE_SIGNING_ALLOWED=NO
```

`contracts/openapi-v1.json` is the deployed API snapshot fetched on October 27, 2026. `scripts/generate_api_client.py` reproducibly generates a catalog of **all 121 HTTP operations** in it: method, route, parameters, body requirement, authentication and successful status codes. Requests and responses are lossless JSON values; this is a transport catalog, not a strongly typed schema SDK. Authentication is an explicit argument. `contracts/explorer-research-v1.json` is an extract of the Explorer research operations from `apgi-api` and is generated into a separate catalog. Refresh snapshots deliberately and regenerate when the server contract changes. `APGI-Explorer/Core` holds the Foundation-only code that Xcode compiles into the app and `Package.swift` builds on Linux.

App Store publication, product delisting, branch protection, and retiring the previous hosting account require account-side changes; editing this repository does not perform them.

### Export Formats

| Format | Extension | Use Case | Features | Status |
| -------- | ----------- | ---------- | ---------- | ---------- |
| JSON | .json | Data interchange | Metadata, versioning | Implemented |
| CSV | .csv | Spreadsheet analysis | Tabular format | Implemented |
| PDF | .pdf | Reports & sharing | Charts, formatted report | Implemented |
| SPSS | .sav | Statistical analysis | Variable labels | Not implemented (rejects export) |
| Stata | .dta | Econometric analysis | Panel data | Not implemented (rejects export) |
| R Script | .R | Statistical computing | R data frame source with descriptions | Implemented as source text |
| Excel | .xlsx | Business analysis | Single worksheet | macOS only |
| APA Report | .pdf | Academic papers | APA-style layout | Implemented |
| MLA Report | .pdf | Academic papers | MLA-style layout | Implemented |
| BibTeX | .bib | Academic writing | Bibliography management | Implemented |
| EndNote | .enw | Research management | Citation software | Implemented |
| XML | .xml | Data exchange | Structured, escaped | Implemented |
| PNG | .png | Visual sharing | Chart image | macOS only |

## Deployment & Distribution

### Distribution Channels

- **Mac App Store**: Intended channel; metadata exists, but nothing has been published from this repository. Submission and delisting happen in App Store Connect.
- **Direct Download**: Pending signing and end-to-end verification of `build_and_notarize.sh` (see below)
- **TestFlight**: Possible through App Store Connect; not configured here
- **Custom Build**: Organizations can build from source

### App Store Distribution

1. **Archive** → **Distribute App** → **App Store Connect**
2. Declare data use in **App Store Connect > App Privacy**
3. Comply with **App Store Review Guidelines** for health/psychological apps

### Direct distribution

The checked-in export options contain a placeholder team ID and a Mac App Store
profile. Decide the signing and distribution channel before using the release
scripts. Verify the exact candidate, including its signature, effective
permissions, checksum and human approvals, as described in
[the release summary](docs/SSOT_RELEASE.md).

### Security & Privacy of Distribution

- **Local Storage**: Data is stored locally by default
- **Encryption**: No app-level encryption layer; macOS sandbox and FileVault apply
- **Keychain Integration**: Used for credentials; research credentials are device-local only
- **Privacy Compliance**: No GDPR or CCPA certification is claimed
- **Analytics**: Disabled in this build. The local event logger transmits no data.
- **Open Source**: Application code is MIT licensed under `LICENSE`; pinned scientific text and records are CC BY 4.0 under `NOTICE.md`. Private answers and personal exports carry no public license.

### Update Mechanism

- **Sparkle Framework**: **Not used.** Updates come through the Mac App Store or a newly notarized build.
- **Delta Updates**: Not implemented
- **Rollback Support**: Not implemented
- **Update Validation**: Code signing and notarization verify releases; there is no separate update-signature scheme

## Additional Resources

### Documentation

- **API Documentation**: The OpenAPI contract at https://api.apgiframework.com/openapi.json, pinned in `contracts/`
- **User Guide**: Onboarding inside the app; no separate guide yet
- **Developer Guide**: This README and `docs/`
- **Research Papers**: No published validation papers; the instrument is exploratory

### Support & Community

- **GitHub Issues**: Bug reports and feature requests
- **Community channels**: none exist (no Discord server, academic forum or newsletter)

### Related Projects

- **apgi-api**: The REST API this client talks to (https://github.com/apgiframework/apgi-api)
- **APGI-Mobile**, **APGI-Cloud**: Planned names; no repositories exist for them today
- **Other APGI repositories**: see [How this relates to the other APGI repositories](#how-this-relates-to-the-other-apgi-repositories)

## APGI SSOT v1.2

- **Specification:** the APGI Single Source of Truth (SSOT) v1.2, published in the [APGI v1.2 archive](https://doi.org/10.5281/zenodo.25024109).
- **Questionnaire scope:** the 35 items describe how a person reports their own processing style. No item measures an APGI parameter.
- **Scoring and interpretation:** group scores are plain averages of answers. The symbols ε, π, θₜ and β are internal labels, not estimates of the SSOT quantities with those names.
- **Pending validation:** no validation study, norms or reliability estimates exist. Research mode stays disabled until its approvals are recorded.

### Controls and evidence

The supplied SSOT and local apgi-lean registry snapshots are pinned under
`contracts/ssot-v1.2`. `contracts/ssot-compliance.json` maps all 32 sections to
Explorer's scope. This is an exploratory questionnaire, not a scientific solver
or registered protocol. Full release compliance is **pending human review**;
passing development checks does not close the SSOT's scientific or external gates.
See [`docs/SSOT_RELEASE.md`](docs/SSOT_RELEASE.md) for the concrete decisions and evidence required.

State illustrations carry Proposed, E0 and unresolved records in
`contracts/illustration-register.json`. Their original units stay separate in
comparison rows. The map shows signed editorial coordinates, not a dynamical phase
space. No population rates, physiological calibration or predictive transition
probabilities are inferred. Additional answer groups are labeled “Change and
recovery responses” and “Context sensitivity responses”; higher answers do not
mean greater stability or fit. Existing stored keys and scoring remain unchanged.

New profile aggregates retain source and scoring provenance through Core Data,
backup and export. Legacy profiles remain explicitly unknown rather than being
assigned today's version. Export writer provenance is recorded separately.
[Privacy & Data Security](#privacy--data-security) describes local retention and deletion.

```sh
python3 scripts/check_ssot_compliance.py --write  # regenerate derived views
python3 scripts/check_ssot_compliance.py          # development conformance controls
python3 -m unittest discover -s scripts -p 'test_*.py'
python3 scripts/check_ssot_compliance.py --release # requires human decisions and release artifacts
```

The release workflow blocks publication when the final command fails. Neither
`--write` nor the developer check approves a source, claim, exclusion or release.

## License & Legal

### License

Application code is MIT licensed; see `LICENSE`. Scientific reference attribution and its separate CC BY 4.0 terms are recorded in `NOTICE.md`.

### Third-Party Licenses

- **SwiftUI**: Apple proprietary framework
- **Core Data**: Apple proprietary framework
- **Charts**: Apple proprietary framework
- **PDFKit**: Apple proprietary framework

### Academic Use

This software is intended for exploratory and research-preparation use. It is not a validated instrument, and use in research should follow the ethical guidelines that apply to psychological assessment and the study's own consent process.

### Medical Disclaimer

This software is not a medical device and should not be used for clinical diagnosis. Always consult qualified healthcare professionals for medical decisions.
