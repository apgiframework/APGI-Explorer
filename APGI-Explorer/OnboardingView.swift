import SwiftUI

struct OnboardingStep: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let description: String
    let imageName: String
    let imageType: ImageType
    let tips: [String]
    let highlightColor: Color

    enum ImageType {
        case system
        case asset
    }
}

struct OnboardingView: View {
    @State private var currentStep = 0
    @EnvironmentObject private var appState: AppState
    var onFinished: (() -> Void)?

    private static let steps: [OnboardingStep] = [
        OnboardingStep(
            title: "Welcome to APGI Explorer",
            subtitle: "Reflect on your recent experiences",
            description: "This exploratory questionnaire summarizes what you report. It cannot diagnose a condition or predict how you will behave.",
            imageName: "APGILogo",
            imageType: .asset,
            tips: [
                "Answer 35 questions",
                "Read your response summaries",
                "Browse educational examples",
                "Compare saved profiles"
            ],
            highlightColor: .blue
        ),
        OnboardingStep(
            title: "Taking the quiz",
            subtitle: "Choose one answer per question",
            description: "Pick the option that best describes your experience. There are no right answers.",
            imageName: "doc.text.magnifyingglass",
            imageType: .system,
            tips: [
                "Select an answer to enable Next",
                "Use Previous to review an answer",
                "Pause and resume on this device",
                "Answer all 35 questions to see your results"
            ],
            highlightColor: .teal
        ),
        OnboardingStep(
            title: "What the quiz covers",
            subtitle: "Four response groups",
            description: "Each group summarizes a different part of your self-report.",
            imageName: "atom",
            imageType: .system,
            tips: [
                ScoreLabels.reactivity,
                ScoreLabels.prioritisation,
                ScoreLabels.threshold,
                ScoreLabels.bodySignal
            ],
            highlightColor: .indigo
        ),
        OnboardingStep(
            title: "Browse states",
            subtitle: "Explore educational examples",
            description: "States illustrate ideas in the APGI framework. Their values do not measure your responses.",
            imageName: "square.grid.3x3",
            imageType: .system,
            tips: [
                "Open States to browse examples",
                "Select a state to read its description",
                "Review the illustration units",
                "Open Visualization to explore the examples"
            ],
            highlightColor: .purple
        ),
        OnboardingStep(
            title: "Reading your results",
            subtitle: "Reflect on your choices",
            description: "Your profile summarizes your answers. Its numbers do not rank you against other people.",
            imageName: "chart.bar.fill",
            imageType: .system,
            tips: [
                "Review the chart in Overview",
                "Read the extra groups in Details",
                "Use Reflection to consider your answers",
                "Save a named profile if you want to compare it later"
            ],
            highlightColor: .orange
        ),
        OnboardingStep(
            title: "Compare saved profiles",
            subtitle: "Review two sets of answers",
            description: "The Compare tab shows differences between saved profiles. Differences alone do not establish a change in your health.",
            imageName: "chart.line.uptrend.xyaxis",
            imageType: .system,
            tips: [
                "Save two profiles to compare",
                "Select a profile in each menu",
                "Choose a chart or table",
                "Review the values side by side"
            ],
            highlightColor: .green
        ),
        OnboardingStep(
            title: "Your data",
            subtitle: "Personal sessions stay on this device",
            description: "The app stores answers, edits and response times locally. Research participation is disabled.",
            imageName: "sparkles",
            imageType: .system,
            tips: [
                "Read the policy in Settings",
                "Choose whether to keep local crash reports",
                "Delete local questionnaire data in Privacy",
                "Manage exported copies separately"
            ],
            highlightColor: .pink
        ),
        OnboardingStep(
            title: "Ready to begin",
            subtitle: "Open the Quiz tab",
            description: "Choose a comfortable time to answer. You can pause if you need a break.",
            imageName: "checkmark.seal.fill",
            imageType: .system,
            tips: [
                "Think about recent experiences",
                "Choose the closest answer",
                "Review your answers at your own pace",
                "Select See Results after the last question"
            ],
            highlightColor: .blue
        )
    ]

    var body: some View {
        VStack {
            self.mainContent
            self.bottomIndicator
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.primaryBackground)
    }

    private var mainContent: some View {
        ScrollView {
            self.stepView(for: Self.steps[currentStep], at: currentStep)
                .frame(maxWidth: .infinity)
        }
        .id(currentStep)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func stepView(for step: OnboardingStep, at index: Int) -> some View {
        OnboardingStepView(step: step, isLastStep: index == OnboardingView.steps.count - 1) {
            if index == OnboardingView.steps.count - 1 {
                self.appState.completeOnboarding()
                self.onFinished?()
            } else {
                withAnimation(.easeInOut(duration: 0.3)) {
                    self.currentStep = index + 1
                }
            }
        }
    }

    private var bottomIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0 ..< OnboardingView.steps.count, id: \.self) { index in
                self.indicatorCircle(for: index)
            }
        }
        .padding(.bottom, 20)
    }

    private func indicatorCircle(for index: Int) -> some View {
        Circle()
            .fill(index == self.currentStep ? Color.blue : Color.gray.opacity(0.5))
            .frame(width: 8, height: 8)
            .scaleEffect(index == self.currentStep ? 1.2 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: self.currentStep)
            .accessibleTap(
                action: {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        self.currentStep = index
                    }
                },
                accessibilityLabel: "Step \(index + 1) of \(Self.steps.count)",
                accessibilityHint: index == self.currentStep ? "Current step" : "Go to step \(index + 1)"
            )
    }
}

struct OnboardingStepView: View {
    let step: OnboardingStep
    let isLastStep: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            // Image
            Group {
                if self.step.imageType == .system {
                    Image(systemName: self.step.imageName)
                        .font(.system(size: 80))
                        .foregroundColor(self.step.highlightColor)
                } else {
                    Image(self.step.imageName)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 200)
                }
            }
            .padding(.bottom, 20)

            // Title and Subtitle
            VStack(spacing: 8) {
                Text(self.step.title)
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text(self.step.subtitle)
                    .font(.title3)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal)
            .multilineTextAlignment(.center)

            // Description
            Text(self.step.description)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
                .padding(.vertical, 20)

            // Tips
            if !self.step.tips.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(self.step.tips, id: \.self) { tip in
                        HStack(alignment: .top) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(self.step.highlightColor)
                            Text(tip)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding()
                .background(AppColors.secondaryBackground)
                .cornerRadius(10)
                .padding(.horizontal, 40)
            }

            Spacer()

            // Buttons
            HStack(spacing: 16) {
                // Continue/Get Started Button
                Button(
                    action: self.action,
                    label: {
                        Text(
                            self.isLastStep
                                ? "Get Started"
                                : "Continue"
                        )
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: self.isLastStep ? 120 : 200)
                        .padding()
                        .background(self.step.highlightColor)
                        .cornerRadius(10)
                    }
                )
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.bottom, 40)
        }
        .padding()
        .frame(maxWidth: 600)
    }
}

struct OnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        let appState = AppState.shared

        return Group {
            OnboardingView()
                .environmentObject(appState)
                .frame(width: 800, height: 600)

            // Dark mode preview
            OnboardingView()
                .environmentObject(appState)
                .frame(width: 800, height: 600)
                .preferredColorScheme(.dark)
        }
    }
}
