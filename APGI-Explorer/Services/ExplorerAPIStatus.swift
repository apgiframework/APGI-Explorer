import Combine
import SwiftUI

@MainActor
final class ExplorerAPIStatus: ObservableObject {
  static let shared = ExplorerAPIStatus()
  @Published private(set) var message = "Connection not checked"
  @Published private(set) var isChecking = false
  @Published private(set) var policy: ExplorerReleasePolicy?
  private let client = APGIAPIClient()

  func refresh() async {
    guard !isChecking else { return }
    isChecking = true
    policy = nil
    defer { isChecking = false }
    do {
      let metadata = try await client.metadata()
      let policy = try ExplorerReleasePolicy(metadata: metadata)
      self.policy = policy
      message = "Connected · \(policy.releaseState)"
    } catch {
      message = error.localizedDescription
    }
  }
}
