import Foundation

// Moved here so the scorer and its tests run in the portable (Linux) package as well as in the app.

// MARK: - Parameter levels

nonisolated enum ParameterLevel: String, CaseIterable, Sendable {
  case veryLow = "Very Low"
  case low = "Low"
  case moderate = "Moderate"
  case high = "High"
  case veryHigh = "Very High"

  static func category(for score: Double) -> Self {
    switch score {
    case 0 ..< 25: .veryLow
    case 25 ..< 40: .low
    case 40 ..< 60: .moderate
    case 60 ..< 75: .high
    default: .veryHigh
    }
  }
}

// MARK: - Profile

nonisolated struct APGIProfile: Codable, Equatable, Sendable {
    var epsilon: Double // 0-100 normalized
    var precision: Double
    var threshold: Double
    var somaticBias: Double
    var interactionScore: Double
    var temporalStability: Double
    var environmentalFit: Double

    var epsilonCategory: ParameterLevel { .category(for: epsilon) }

    var precisionCategory: ParameterLevel { .category(for: precision) }

    var thresholdCategory: ParameterLevel { .category(for: threshold) }

    var somaticCategory: ParameterLevel { .category(for: somaticBias) }

    var interactionCategory: ParameterLevel { .category(for: interactionScore) }

    var temporalCategory: ParameterLevel { .category(for: temporalStability) }

    var environmentalCategory: ParameterLevel { .category(for: environmentalFit) }

    /// Computed properties for export compatibility
    var overall: Double {
        (self.epsilon + self.precision + self.threshold + self.somaticBias) / 4.0
    }

}
