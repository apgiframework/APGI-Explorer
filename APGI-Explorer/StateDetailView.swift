import SwiftUI

/// A readable presentation of the reference values stored for a state.
struct StateParameterSummary: Identifiable {
  let id: String
  let value: String
  let detail: String?

  static func summaries(for parameters: APGIParameters) -> [StateParameterSummary] {
    let prediction = parameters.predictionError
    let precision = parameters.precision
    let threshold = parameters.threshold
    let bias = parameters.somaticBias

    return [
      StateParameterSummary(
        id: "Illustrative input (\(prediction.context.description))",
        value: "\(range(prediction.accuracy.min, prediction.accuracy.max))\(unit(prediction.accuracy.unit)) · \(prediction.context.description)",
        detail: prediction.description
      ),
      StateParameterSummary(
        id: "Illustrative information prioritisation",
        value: "Task: \(precisionLevel(precision.task)) · Distractor: \(precisionLevel(precision.distractor))",
        detail: precision.description
      ),
      StateParameterSummary(
        id: "Illustrative attention",
        value: "Adjustment: \(number(threshold.adjustment))\(unit(threshold.unit)) · Variation: ±\(number(threshold.variance))\(unit(threshold.unit)) · \(threshold.stability.description.capitalized)",
        detail: threshold.description
      ),
      StateParameterSummary(
        id: "Illustrative body-signal attention",
        value: "\(range(bias.min, bias.max)) · \(bias.dominance.description.capitalized)",
        detail: bias.description
      )
    ]
  }

  private static func number(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(0...6)))
  }

  private static func range(_ min: Double, _ max: Double) -> String {
    min == max ? number(min) : "\(number(min))–\(number(max))"
  }

  private static func unit(_ unit: ParameterRange.Unit) -> String {
    switch unit {
    case .percentage: "%"
    case .sigma: "σ"
    case .milliseconds: " ms"
    case .seconds: " s"
    case .accuracy: " accuracy"
    case .ratio: " ratio"
    }
  }

  private static func precisionLevel(_ level: PrecisionProfile.PrecisionLevel) -> String {
    if case .baseline = level { return level.description }
    return "\(level.description) (\(number(level.value)) illustration units)"
  }
}

struct StateDetailView: View {
  let state: PsychologicalState

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        VStack(alignment: .leading, spacing: 8) {
          Text(state.name)
            .font(.largeTitle.weight(.semibold))
            .foregroundStyle(.primary)
          Text(state.displayDescription)
            .font(.title3)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }

        VStack(alignment: .leading, spacing: 8) {
          Text("Illustrative reference")
            .font(.headline)
          Text(ScientificProvenance.illustrationNotice)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }

        VStack(alignment: .leading, spacing: 0) {
          Text("Illustration coordinates")
            .font(.headline)
            .padding(.bottom, 16)

          let summaries = StateParameterSummary.summaries(for: state.parameters)
          ForEach(Array(summaries.enumerated()), id: \.element.id) { index, summary in
            if index > 0 { Divider().padding(.vertical, 16) }
            StateParameterRow(summary: summary)
          }
        }
      }
      .frame(maxWidth: 680, alignment: .leading)
      .padding(.horizontal, 20)
      .padding(.vertical, 24)
      .frame(maxWidth: .infinity, alignment: .center)
    }
    .navigationTitle(state.name)
  }
}

private struct StateParameterRow: View {
  let summary: StateParameterSummary

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(summary.id)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.secondary)
      Text(summary.value)
        .font(.body.weight(.medium))
        .fixedSize(horizontal: false, vertical: true)
      if let detail = summary.detail, !detail.isEmpty {
        Text(detail)
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
