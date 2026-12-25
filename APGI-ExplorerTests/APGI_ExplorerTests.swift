import Testing
@testable import APGI_Explorer

struct APGI_ExplorerTests {
  @MainActor
  @Test func stateSearchRespectsInput() throws {
    let service = StateSearchService()
    let states = PsychologicalState.exampleStates
    let match = try #require(states.first)
    #expect(service.search(query: "  \(match.name)  ", in: [match]).map(\.id) == [match.id])
    #expect(service.search(query: match.name, in: []).isEmpty)
    #expect(service.search(query: "  \n", in: states).map(\.id) == states.map(\.id))
  }
}
