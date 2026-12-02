import SwiftUI

struct HowToUseAppView: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 28) {
        Text("A guide to the questionnaire, results, and other areas of APGI Explorer.")
          .font(.title3)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 680, alignment: .leading)

        guideSection("Complete the questionnaire", symbol: "checklist") {
          Text("Choose **Quiz**, then answer each of the 35 questions "
            + "using the option that best fits your experience. Every question needs an answer before results can be calculated.")
          Text("Your answers stay on this device in personal mode. You can leave and resume an in-progress session.")
        }

        guideSection("Read your results", symbol: "chart.xyaxis.line") {
          Text("Your results summarize your own answers across four descriptive areas and may show an exploratory response grouping. "
            + "They are not validated measures, a diagnosis, or a description of a fixed personality type.")
          Text("Use the charts to explore your answers. Compare is for looking across saved profiles when you have more than one.")
        }

        guideSection("Explore the app", symbol: "square.grid.2x2") {
          Text("Use the navigation bar to move between Quiz, States, Visualization, Compare, and Settings. "
            + "States and Visualization are reference and exploration areas; they do not change your questionnaire results.")
        }

        guideSection("Change preferences and manage data", symbol: "gearshape") {
          Text("Open **Settings** from the navigation bar. General and Appearance contain app preferences; Charts contains chart options; "
            + "Data & Privacy includes privacy information and data actions; Export & Backup contains profile backup and import tools.")
          Text("Some system permissions, such as notifications, are also controlled in your device’s system settings.")
        }

        Text("Personal mode works without sending questionnaire answers to APGI. "
          + "The app may request public release information from the APGI API; that request does not include your answers.")
          .font(.callout)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 680, alignment: .leading)
      }
      .frame(maxWidth: 760, alignment: .leading)
      .padding(24)
      .frame(maxWidth: .infinity, alignment: .center)
    }
    .navigationTitle("How to use the app")
    #if os(iOS)
      .navigationBarTitleDisplayMode(.inline)
    #endif
    .appNavigationActions(showsHelp: false)
  }

  @ViewBuilder
  private func guideSection<Content: View>(
    _ title: String,
    symbol: String,
    @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Label(title, systemImage: symbol)
        .font(.headline)
      VStack(alignment: .leading, spacing: 10, content: content)
        .font(.body)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: 680, alignment: .leading)
  }
}

#Preview {
  NavigationStack {
    HowToUseAppView()
  }
}
