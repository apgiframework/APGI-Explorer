import Foundation

// MARK: - Chart Data Models

struct ChartDataPoint: Identifiable, Equatable {
  var id: String { "\(profileName):\(parameter)" }
  let parameter: String
  let value: Double
  let profileName: String
}
