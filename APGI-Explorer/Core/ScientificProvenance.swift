import Foundation

/// Versioned interpretation limits shared by the interface and every export writer.
nonisolated enum ScientificProvenance {
  static let illustrationNotice = "These unreviewed illustrations are educational hypotheses (Proposed; E0; unresolved). Their"
    + " coordinates are editorial choices, not canonical APGI parameters, measurements, diagnoses or"
    + " predictions. No calibration connects them to questionnaire scores."
  static let additionalGroupsNotice = "Higher numbers indicate choices nearer option 4: more reported change or slower recovery, and"
    + " greater context sensitivity or difficulty. These mixed item groups do not measure stability, fit"
    + " or a psychological trait."
  static let scopeNotice = "APGI v1.2 concerns access consciousness: information available for report, decisions and"
    + " deliberate control. This questionnaire does not test its core commitments or establish"
    + " phenomenal consciousness."
}

/// The current writer is pinned independently of the original scoring run.
/// Old stored aggregates must never be assigned a fabricated bank/commit history.
nonisolated struct ResultProvenance: Codable, Equatable, Sendable {
  let schema: String
  let instrumentID: String
  let bankVersion: String?
  let questionnaireSHA256: String?
  let scoringSHA256: String?
  let sourceTreeSHA256: String?
  let ssotVersion: String?
  let ssotSHA256: String?
  let analysisMode: String
  let excludedFromNorms: Bool
  let softwareLicense: String
  let recordLicense: String
  let inputHistory: String

  static var current: Self {
    Self(schema: "explorer-result-provenance/1", instrumentID: ResearchPins.instrumentID,
         bankVersion: "local-source-v1", questionnaireSHA256: ScientificSourcePins.questionnaireSHA256,
         scoringSHA256: ScientificSourcePins.scoringSHA256,
         sourceTreeSHA256: ScientificSourcePins.sourceTreeSHA256,
         ssotVersion: "1.2", ssotSHA256: ScientificSourcePins.ssotSHA256,
         analysisMode: "exploratory", excludedFromNorms: true, softwareLicense: "MIT",
         recordLicense: "Private user data; no public license granted",
         inputHistory: "Local aggregate snapshot; item-level responses are retained separately in the personal session"
           + " journal, not embedded in this profile")
  }

  static var legacy: Self {
    Self(schema: "explorer-result-provenance/1", instrumentID: ResearchPins.instrumentID,
         bankVersion: nil, questionnaireSHA256: nil, scoringSHA256: nil, sourceTreeSHA256: nil,
         ssotVersion: nil, ssotSHA256: nil,
         analysisMode: "exploratory", excludedFromNorms: true, softwareLicense: "MIT",
         recordLicense: "Private user data; no public license granted",
         inputHistory: "Original bank, scoring version and raw-response provenance unavailable; stored aggregates"
           + " preserved without reconstructing history")
  }

  var fields: [(String, String)] {
    [("provenance_schema", schema), ("instrument_id", instrumentID),
     ("local_bank_version", bankVersion ?? "unknown (legacy)"),
     ("questionnaire_sha256", questionnaireSHA256 ?? "unknown (legacy)"),
     ("scoring_sha256", scoringSHA256 ?? "unknown (legacy)"),
     ("source_tree_sha256", sourceTreeSHA256 ?? "unknown (legacy)"),
     ("ssot_version", ssotVersion ?? "unknown (legacy)"), ("ssot_sha256", ssotSHA256 ?? "unknown (legacy)"),
     ("analysis_mode", analysisMode), ("excluded_from_norms", String(excludedFromNorms)),
     ("software_license", softwareLicense), ("record_license", recordLicense),
     ("input_history", inputHistory)]
  }
}
