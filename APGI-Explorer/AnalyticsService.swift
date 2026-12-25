import OSLog

protocol AnalyticsService {
  func track(event: AnalyticsEvent)
  func enable(_ enabled: Bool)
}

/// Only fixed event names can reach the local log. Do not attach questionnaire data.
enum AnalyticsEvent: String {
  case quizCompleted = "quiz_completed"
  case stateViewed = "state_viewed"
  case profileCreated = "profile_created"
  case comparisonStarted = "comparison_started"
  case handoffActivityRestored = "handoff_activity_restored"
}

final class ConsoleAnalyticsService: AnalyticsService {
  static let shared = ConsoleAnalyticsService()
  private var isEnabled = false
  private let log: (String) -> Void

  init(log: @escaping (String) -> Void = { name in
    os_log("[Analytics] %{public}@", log: OSLog.default, type: .info, name)
  }) {
    self.log = log
  }

  func track(event: AnalyticsEvent) {
    guard isEnabled else { return }
    log(event.rawValue)
  }

  func enable(_ enabled: Bool) {
    isEnabled = enabled
  }
}
