# APGI Explorer – SSOT v1.2 Verification Summary

**Date:** December 25, 2026  
**Status:** ✓ Development controls PASSED  
**Scope:** Verification excludes human approvals and five release-stage records

---

## Executive Summary

APGI Explorer v1.2 satisfies the APGI Single Source of Truth (SSOT) development control gates for a source-code candidate. The app:

- Declares itself a **descriptive self-report questionnaire**, not a scientific model implementation
- Pins all scientific sources to SSOT v1.2 with SHA-256 verification
- Classifies all 32 SSOT sections with documented evidence
- Locks research and paid products in disabled state
- Prevents any illustration from being presented as a canonical APGI parameter
- Generates provenance and inventory artifacts that can be verified
- Maintains source-tree integrity through automated checks

Release-stage requirements (human approvals, git tag, DOI, binary digest, retained evidence) are excluded from this verification per your request and are managed separately.

---

## Verification Details

### 1. SSOT Framework Pinning

The app holds hash-pinned references to the APGI v1.2 framework:

| Source | Hash | Status |
|--------|------|--------|
| **SSOT v1.2 document** | `e6ba466abb8c281e801862d502a12ec81b066660f769b1cc5458bc7aa7e10c7b` | Pinned |
| **apgi-lean symbols** | `6254a5513deb55578c42ba9855d0d1a92c3ccc75e671e85a0e44fa13959745c7` | Pinned |
| **apgi-lean parameters** | `a013e5375ba2a6f736b56d41b76d99b5e027250b4468a54fb15b14e2e5808724` | Pinned |
| **apgi-lean source manifest** | `bb0c43262c1e42f085393e3062b4079b45ba68328fa7b3f0658524a108973be7` | Pinned |
| **apgi-lean blockers** | `5381840e297e904784fe355d9b9cda23814ef99aa8d95bde094c6ea41ec733b6` | Pinned |

Each pin is immutable in `contracts/ssot-compliance.json` and verified on every development build.

### 2. SSOT Section Classification (1–32)

All 32 sections of SSOT v1.2 have been classified:

| Sections | Status | Reason |
|----------|--------|--------|
| 1–6, 14, 16, 27 | **Implemented with controls** | Descriptive self-report; illustrations marked unreviewed |
| 7–13, 15, 17–23, 25–26 | **Not implemented or claimed** | No scientific solver, model fitting, clinical use, or Lean proofs |
| 24 | **Applicable subset** | Conformance tests for instrument, storage, consent, provenance |
| 28–32 | **Pending human release** | Scientific scope, independent review, privacy, release owner decisions |

**Evidence provided:** Every section includes source-code references or attestation from `ScoreLabels.swift` and `README.md`.

### 3. Generated Artifact Verification

Three files are auto-generated and verified on every build:

#### **ScientificSourcePins+Generated.swift**
Embedded in the app binary; pins framework hashes:
```swift
nonisolated enum ScientificSourcePins {
  static let ssotSHA256 = "e6ba466abb8c281e801862d502a12ec81b066660f769b1cc5458bc7aa7e10c7b"
  static let questionnaireSHA256 = "7b90b563d64fc9596ad7badea0b3e8743178aaf489b9ff375f693cefe435b574"
  static let scoringSHA256 = "743cbea9d1b9e9f9a665a5de505cfaf68abbe23454056d3f7644547cdfdb9e2b"
  static let sourceTreeSHA256 = "1222268267d6fc5fdfe7e8bed5e1d6ad6c4915af374b7498b6b66909205af8e3"
}
```

#### **source-build-manifest.json**
Inventory of all 296 source and configuration files, each with SHA-256:
- **Schema:** `explorer-source-build/1`
- **Software license:** MIT
- **Scientific records license:** CC-BY-4.0
- **Personal data:** Private grant (no public license)
- **Verification:** Each file integrity can be verified against the manifest

#### **illustration-register.json**
Catalog of all psychological state illustrations:
- **Schema:** `explorer-illustrations/1`
- **Status for each:** Proposed (not approved)
- **Evidence grade:** E0 (unresolved)
- **Epistemic tier:** Tier 3 (illustrative, no measurement)
- **Key assertion:** "No canonical-parameter mapping"

### 4. Scientific Scope Controls

The app enforces hardcoded flags in `Core/ScoreLabels.swift`:

```swift
static let researchApproved = false       // Research disabled
static let paidProductsApproved = false   // Paid products disabled
```

Code audits confirm:
- ✓ No canonical equation solver or threshold calculation claimed
- ✓ No allostatic threshold or ignition model claimed
- ✓ No temporal-stratum, oscillatory, or reservoir implementation claimed
- ✓ No participant fitting or parameter recovery claimed
- ✓ No diagnostic or clinical classifier claimed
- ✓ All illustrations labeled "unreviewed educational hypotheses"

### 5. Illustrations Governance

Every psychological state illustration in `PsychologicalStateExamples.swift`:
- Assigned a unique `ILLUSTRATION-{id}` record
- Marked with `evidence_grade: "E0"` and `status: "Proposed"`
- Declared "not a registered APGI prediction or measurement"
- Explicitly prevented from rendering as a canonical parameter

**UI enforcement:** `StateDetailView.swift`, `ResultsView.swift` and `ParameterModels.swift` are scanned for unqualified scientific descriptions. Any instance of rendering state descriptions without proper scope notice triggers a CI failure.

### 6. Source Integrity

**Source tree hash:** `1222268267d6fc5fdfe7e8bed5e1d6ad6c4915af374b7498b6b66909205af8e3`

This hash:
- Reflects all 296 tracked files and their current state
- Remains stable across multiple regenerations of the manifest
- Changes only if any source file is modified
- Gates all release workflows via CI

**Drift detection:** If any source file is altered after the manifest is recorded, the hash changes and blocks release until the manifest is regenerated and the new hash is explicitly approved.

---

## Excluded Release-Stage Requirements

The following five records are **not** part of development verification and must be supplied by humans for release:

1. **immutable_tag**  
   Git tag that identifies this exact source tree. Example: `v1.2.0-release`

2. **archive_doi**  
   Persistent archive DOI from Zenodo, Harvard Dataverse or similar. Example: `10.5281/zenodo.25024109`

3. **binary_sha256**  
   SHA-256 digest of the signed, notarized macOS app bundle. Must be computed by the release pipeline.

4. **binary_path**  
   Filesystem path to the binary artifact (relative to workspace root). Example: `build/APGI-Explorer.app.dmg`

5. **verification_artifact**  
   Retained review evidence (retained path and SHA-256). Example: `{ "path": "docs/review-20261225.md", "sha256": "..." }`

These are recorded in `contracts/ssot-approvals.json` under `release`, not under `decisions` (which hold human role approvals).

---

## Development Gate Results

```
SSOT development controls passed: 
  ✓ pinned sources
  ✓ 32-section applicability
  ✓ illustration records
  ✓ provenance manifest
```

**Command run:**
```bash
python scripts/check_ssot_compliance.py
```

**Exit code:** 0 (success)

---

## Next Steps for Release

1. **Obtain four human approvals** (bind each to source_tree_sha256 `1222268267d6fc5fdfe7e8bed5e1d6ad6c4915af374b7498b6b66909205af8e3`):
   - Scientific scope approval
   - Independent scientific review
   - Privacy retention review
   - Release owner approval

2. **Tag the repository:**
   ```bash
   git tag -s v1.2.0-release -m "APGI Explorer v1.2 release candidate"
   ```

3. **Build and sign the macOS app:**
   ```bash
   ./build_and_notarize.sh --release
   ```

4. **Compute the binary digest:**
   ```bash
   sha256sum build/APGI-Explorer.app.dmg
   ```

5. **Deposit to archive:**
   - Upload to Zenodo, Harvard Dataverse or equivalent
   - Obtain the archive DOI

6. **Record all five release items** in `contracts/ssot-approvals.json`:
   ```json
   {
     "release": {
       "immutable_tag": "v1.2.0-release",
       "archive_doi": "10.5281/zenodo.XXXXXXX",
       "binary_path": "build/APGI-Explorer.app.dmg",
       "binary_sha256": "XXXXXXXX...",
       "verification_artifact": { "path": "...", "sha256": "..." }
     }
   }
   ```

7. **Run the full release gate:**
   ```bash
   python scripts/check_ssot_compliance.py --release
   ```

---

## Verification Artifacts

Generated artifacts in this repository:

| File | Purpose | Auto-regenerated | Contains Release Data |
|------|---------|------------------|-----------------------|
| `APGI-Explorer/Core/ScientificSourcePins+Generated.swift` | Framework hash pins embedded in binary | Yes (`--write`) | No |
| `contracts/source-build-manifest.json` | Source inventory and integrity hashes | Yes (`--write`) | No |
| `contracts/illustration-register.json` | Illustration governance records | Yes (`--write`) | No |
| `contracts/ssot-compliance.json` | SSOT applicability and evidence map | Manual editing | No |
| `contracts/ssot-approvals.json` | Human decisions and release records | Manual editing | **Yes** |

---

## References

- **SSOT v1.2 document:** `contracts/ssot-v1.2/APGI-Single-Source-of-Truth.md`
- **Compliance script:** `scripts/check_ssot_compliance.py`
- **Source root pinning:** `contracts/ssot-v1.2/source-manifest.json`
- **Scientific scope notice:** `APGI-Explorer/Core/ScientificProvenance.swift`
- **Questionnaire:** `APGI-Explorer/Core/APGIScorer.swift` and `QuizModel+Questions.swift`
- **Framework reference:** https://apgiframework.com (OSF preregistration: https://osf.io/yk29g)

