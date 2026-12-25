import Combine
import CoreData
import Foundation

extension ProfileEntity {
  /// Stored in the existing binary attribute; old dictionaries remain readable.
  private struct StoredResult: Codable {
    let results: [String: Int]
    let provenance: ResultProvenance?
  }

  func toQuizProfile() throws -> QuizProfile {
    guard let resultsData else { throw PersistenceError.invalidData }
    let decoder = JSONDecoder()
    let results: [String: Int]
    let provenance: ResultProvenance?
    if let stored = try? decoder.decode(StoredResult.self, from: resultsData) {
      results = stored.results
      provenance = stored.provenance
    } else if let legacy = try? decoder.decode([String: Int].self, from: resultsData) {
      results = legacy
      provenance = nil
    } else { throw PersistenceError.invalidData }

    return QuizProfile(
      id: id,
      name: name,
      dateCreated: dateCreated,
      dateModified: dateModified,
      results: results,
      provenance: provenance
    )
  }

  func update(from profile: QuizProfile) throws {
    self.id = profile.id
    self.name = profile.name
    self.dateCreated = profile.dateCreated
    self.dateModified = profile.dateModified
    self.resultsData = try JSONEncoder().encode(StoredResult(results: profile.results, provenance: profile.provenance))

    let apgiProfile = QuizModel.calculateAPGIProfile(from: profile.results)
    self.epsilon = apgiProfile.epsilon
    self.precision = apgiProfile.precision
    self.threshold = apgiProfile.threshold
    self.somaticBias = apgiProfile.somaticBias
  }
}

enum PersistenceError: LocalizedError {
  case invalidData
  case saveFailed(Error)
  case fetchFailed(Error)
  case deleteFailed(Error)

  var errorDescription: String? {
    switch self {
    case .invalidData:
      "The profile data is corrupted or invalid"
    case .saveFailed(let error):
      "Failed to save: \(error.localizedDescription)"
    case .fetchFailed(let error):
      "Failed to load profiles: \(error.localizedDescription)"
    case .deleteFailed(let error):
      "Failed to delete profile: \(error.localizedDescription)"
    }
  }
}
