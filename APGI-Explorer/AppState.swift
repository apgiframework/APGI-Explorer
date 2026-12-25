import Combine
import Foundation
import SwiftUI

class AppState: ObservableObject {
  @Published private(set) var hasCompletedOnboarding = UserDefaultsManager.shared.hasCompletedOnboarding

  static let shared = AppState()

  private init() {
  }

  func completeOnboarding() {
    UserDefaultsManager.shared.hasCompletedOnboarding = true
    self.hasCompletedOnboarding = true
  }
}
