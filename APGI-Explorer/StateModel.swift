import Combine
import Foundation

@MainActor
class StateModel: ObservableObject {
  @Published var states = PsychologicalState.exampleStates

  func loadStates() async {
    states = PsychologicalState.exampleStates
  }

  /// Rank only compatible illustrations. Equal distances use a stable label order.
  func findSimilarStates(to state: PsychologicalState, limit: Int = 5) async -> [PsychologicalState] {
    guard limit > 0 else { return [] }
    let candidates = states.filter { $0.id != state.id && $0.hasComparableCoordinates(to: state) }
    return candidates
      .map { ($0, state.similarity(to: $0)) }
      .sorted { lhs, rhs in
        if lhs.1 == rhs.1 { return lhs.0.id < rhs.0.id }
        return lhs.1 > rhs.1
      }
      .prefix(limit)
      .map(\.0)
  }
}
