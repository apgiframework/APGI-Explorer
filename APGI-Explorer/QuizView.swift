import Intents
import OSLog
import SwiftUI

#if canImport(UIKit)
  import UIKit
#endif

struct QuizView: View {
  @StateObject private var quizModel = QuizModel()
  @State private var currentQuestionIndex = 0
  @State private var isNavigatingToResults = false
  @State private var handoffActivity: NSUserActivity?
  @State private var isPaused = false
  @State private var draftSaveError: String?
  @State private var sessionDeleted = false

  private let savedQuizKey = "savedQuizState"

  var body: some View {
    self.mainContent
      .navigationBarBackButtonHidden(true)
      .navigationDestination(isPresented: $isNavigatingToResults) {
        ResultsView(quizModel: quizModel)
      }
      .alert("Session could not be saved", isPresented: Binding(
        get: { draftSaveError != nil }, set: { if !$0 { draftSaveError = nil } })) {
        Button("OK", role: .cancel) {}
      } message: { Text(draftSaveError ?? "") }
      .onAppear {
        guard !sessionDeleted else { return }
        self.loadQuizState()
        self.quizModel.presentQuestion(at: self.currentQuestionIndex)
        self.setupHandoffActivity()
      }
      .onReceive(NotificationCenter.default.publisher(for: .personalDataDeletionStarted)) { _ in
        self.sessionDeleted = true
        self.quizModel.startNewSession()
        self.currentQuestionIndex = 0
        self.draftSaveError = nil
        self.isNavigatingToResults = false
        self.isPaused = false
        self.handoffActivity?.invalidate()
        self.handoffActivity = nil
      }
      .onDisappear {
        self.saveQuizState()
        self.handoffActivity?.invalidate()
        self.handoffActivity = nil
      }
      .onChange(of: self.currentQuestionIndex) { oldValue, newValue in
        // HIGH-001 Fix: Prevent rapid navigation issues
        guard !sessionDeleted, newValue != oldValue else { return }
        guard newValue >= 0, newValue < self.quizModel.questions.count else { return }
        self.quizModel.presentQuestion(at: newValue)
        self.saveQuizState()
        self.updateHandoffActivity()
      }
      .onChange(of: self.quizModel.answers) { oldValue, newValue in
        guard !sessionDeleted, newValue != oldValue else { return }
        self.saveQuizState()
        self.updateHandoffActivity()
      }
      .onContinueUserActivity(HandoffActivity.activityType) { userActivity in
        if let restoredAnswers = HandoffActivity.restoreUserActivity(
          userActivity,
          currentQuestionIndex: $currentQuestionIndex
        ) {
          self.quizModel.restoreAnswers(restoredAnswers)
          ConsoleAnalyticsService.shared.track(event: .handoffActivityRestored)
        }
      }
      .userActivity(HandoffActivity.activityType) { activity in
        activity.isEligibleForSearch = false
        activity.isEligibleForPublicIndexing = false
        // This ensures the activity is updated in the system
        if let handoffActivity {
          activity.userInfo = handoffActivity.userInfo
        }
      }
  }

  @ViewBuilder
  private var mainContent: some View {
    if self.sessionDeleted {
      VStack(spacing: 16) {
        Text("This questionnaire was closed when local data deletion started.")
        Button("Start New Quiz") {
          sessionDeleted = false
          quizModel.presentQuestion(at: 0)
          setupHandoffActivity()
        }
        .buttonStyle(.borderedProminent)
      }
      .padding()
    } else if self.isPaused {
      self.pausedContent
    } else {
      self.quizContent
    }
  }

  private var quizContent: some View {
    ScrollView {
      VStack(spacing: 0) {
        HStack(spacing: 10) {
          Image("APGILogo")
            .resizable()
            .scaledToFit()
            .frame(width: 42, height: 42)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityLabel("APGI logo")
          VStack(alignment: .leading, spacing: 2) {
            Text("APGI Explorer")
              .font(.headline)
            Text("Exploratory self-report, not a diagnostic test.")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
        }
        .padding(.horizontal)
        .padding(.top, 8)
        self.progressBarSection
        self.progressTextSection

        if self.quizModel.questions.indices.contains(self.currentQuestionIndex) {
          self.currentSectionSection
          self.questionSection
          self.navigationButtonsSection
        }
      }
      .frame(maxWidth: .infinity)
    }
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button(action: self.pauseQuiz) {
          Label("Pause", systemImage: "pause.fill")
        }
      }
    }
  }

  private var pausedContent: some View {
    VStack {
      Spacer()
      Text("Quiz Paused")
        .font(.largeTitle)
        .padding()
      Text("Resume when you’re ready.")
        .font(.body)
        .foregroundColor(.secondary)
        .padding()
      Button(action: self.resumeQuiz) {
        Label("Resume Quiz", systemImage: "play.fill")
          .font(.title)
          .padding()
      }
      .buttonStyle(PrimaryButtonStyle())
      Spacer()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.gray.opacity(0.1))
  }

  private var progressBarSection: some View {
    ProgressView(
      value: Double(self.currentQuestionIndex + 1), total: Double(self.quizModel.questions.count)
    )
    .progressViewStyle(.linear)
    .tint(.blue)
    .padding(.horizontal)
    .padding(.top, 8)
  }

  private var progressTextSection: some View {
    Text("Question \(self.currentQuestionIndex + 1) of \(self.quizModel.questions.count)")
      .font(.caption)
      .foregroundColor(.secondary)
  }

  private var liveScoreSection: some View {
    LiveScoreTracker(quizModel: self.quizModel)
      .padding(.horizontal)
  }

  private var currentSectionSection: some View {
    Text(self.sectionName(for: self.quizModel.questions[self.currentQuestionIndex]))
      .font(.caption)
      .foregroundColor(.blue)
      .padding(.vertical, 4)
  }

  private var questionSection: some View {
    QuestionView(
      question: self.quizModel.questions[self.currentQuestionIndex],
      selectedAnswer: self.quizModel.answers[
        self.quizModel.questions[self.currentQuestionIndex].id],
      onAnswer: { answer in
        self.quizModel.selectAnswer(
          for: self.quizModel.questions[self.currentQuestionIndex].id, answer: answer)
      }
    )
  }

  private var navigationButtonsSection: some View {
    HStack {
      if self.currentQuestionIndex > 0 {
        Button(
          action: { self.currentQuestionIndex -= 1 },
          label: {
            Label("Previous", systemImage: "chevron.left")
          }
        )
        .buttonStyle(SecondaryButtonStyle())
      }

      Spacer()

      if self.currentQuestionIndex < self.quizModel.questions.count - 1 {
        Button(
          action: {
            if self.quizModel.answers[self.quizModel.questions[self.currentQuestionIndex].id] != nil {
              self.currentQuestionIndex += 1
            }
          },
          label: {
            Label("Next", systemImage: "chevron.right")
          }
        )
        .buttonStyle(PrimaryButtonStyle())
        .disabled(
          self.quizModel.answers[self.quizModel.questions[self.currentQuestionIndex].id] == nil)
      } else {
        Button {
          guard quizModel.isComplete else { return }
          isNavigatingToResults = true
        } label: {
          Label("See Results", systemImage: "chart.bar.fill")
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(!self.quizModel.isComplete)

      }
    }
    .padding(.horizontal)
    .padding(.vertical, 8)
  }

  private func setupHandoffActivity() {
    self.handoffActivity = HandoffActivity.createUserActivity(
      quizModel: self.quizModel,
      currentQuestionIndex: self.currentQuestionIndex
    )
    self.handoffActivity?.becomeCurrent()
  }

  private func updateHandoffActivity() {
    self.handoffActivity?.invalidate()
    self.handoffActivity = HandoffActivity.createUserActivity(
      quizModel: self.quizModel,
      currentQuestionIndex: self.currentQuestionIndex
    )
    self.handoffActivity?.becomeCurrent()
  }

  private func pauseQuiz() {
    self.saveQuizState()
    self.isPaused = true
  }

  private func resumeQuiz() {
    self.quizModel.presentQuestion(at: self.currentQuestionIndex)
    self.isPaused = false
  }

  private func saveQuizState() {
    guard !sessionDeleted, !quizModel.answers.isEmpty else { return }
    do {
      let state = quizModel.snapshot(at: currentQuestionIndex)
      let data = try JSONEncoder().encode(state)
      try PersistenceController.shared.savePersonalSession(state)
      if quizModel.isComplete && isNavigatingToResults { clearQuizState() } else { UserDefaults.standard.set(data, forKey: self.savedQuizKey) }
    } catch {
      draftSaveError = error.localizedDescription
      os_log("Could not save local session: %{private}@", error.localizedDescription)
    }
  }

  private func loadQuizState() {
    guard let data = UserDefaults.standard.data(forKey: savedQuizKey) else { return }
    do {
      let state = try JSONDecoder().decode(QuizModel.Snapshot.self, from: data)
      quizModel.restore(state)
      currentQuestionIndex = quizModel.currentQuestionIndex
    } catch {
      // Legacy drafts lack item-event provenance and are not research sessions.
      clearQuizState()
    }
  }

  private func clearQuizState() {
    UserDefaults.standard.removeObject(forKey: self.savedQuizKey)
  }

  private func sectionName(for question: QuizQuestion) -> String {
    switch question.parameter {
    case "epsilon": ScoreLabels.reactivity
    case "precision": ScoreLabels.prioritisation
    case "threshold": ScoreLabels.threshold
    case "somatic": ScoreLabels.bodySignal
    case "interactions": "Interaction responses"
    case "temporal": "Change and recovery responses"
    case "environment": "Context sensitivity responses"
    default: ""
    }
  }
}

extension Notification.Name {
  static let personalDataDeletionStarted = Notification.Name("personalDataDeletionStarted")
}

private struct QuestionOptionRow: View {
  let option: QuizOption
  let isSelected: Bool

  let onSelect: () -> Void

  var body: some View {
    Button(action: onSelect) {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
          .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
        Text(option.text).foregroundStyle(.primary)
          .fixedSize(horizontal: false, vertical: true)
        Spacer()
      }
      .padding(12)
      .background(RoundedRectangle(cornerRadius: 10)
        .fill(isSelected ? Color.accentColor.opacity(0.1) : Color.gray.opacity(0.05)))
    }
    .buttonStyle(AppPlainButtonStyle())
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

/// Enhanced QuestionView with selection state
struct QuestionView: View {
  let question: QuizQuestion
  let selectedAnswer: Int?
  let onAnswer: (Int) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(self.question.text)
        .font(.title3)
        .fontWeight(.medium)
        .fixedSize(horizontal: false, vertical: true)

      ForEach(self.question.options) { option in
        QuestionOptionRow(
          option: option,
          isSelected: self.selectedAnswer == option.value,

          onSelect: {
            self.onAnswer(option.value)
          }
        )
      }
    }
    .padding(.horizontal)
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
