import Foundation

/// Each row represents the same descriptive score in every comparison view.
struct ComparisonScore: Identifiable {
  var id: String { category }
  let category: String
  let value1: Int
  let value2: Int
}
