import SwiftUI

/// Unlike units stay in labeled reference rows; there is no synthetic fingerprint.
struct StateComparisonRadar: View {
  let primary: PsychologicalState
  let comparisons: [PsychologicalState]

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
        Text("Compare illustrations").font(.headline)
        Text(ScientificProvenance.illustrationNotice)
          .font(.caption).foregroundStyle(.secondary)
        ForEach([primary] + comparisons) { state in
          VStack(alignment: .leading, spacing: 8) {
            Text(state.name).font(.subheadline.weight(.semibold))
            ForEach(StateParameterSummary.summaries(for: state.parameters)) { summary in
              LabeledContent(summary.id, value: summary.value).font(.caption)
            }
          }
          .accessibilityElement(children: .combine)
          Divider()
        }
    }
    .padding(.vertical, 8)
  }
}
