import Foundation

/// Search the supplied collection directly. A query alone cannot identify its source data.
final class StateSearchService {
  func search(query: String, in states: [PsychologicalState]) -> [PsychologicalState] {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !term.isEmpty else { return states }
    return states.filter { state in
      state.name.localizedCaseInsensitiveContains(term) || state.description.localizedCaseInsensitiveContains(term)
    }
  }
}
