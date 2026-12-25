import SwiftUI

// MARK: - General Settings View

struct GeneralSettingsView: View {
  @AppStorage("showTooltips") private var showTooltips: Bool = true

  var body: some View {
    ScrollView {
      VStack(spacing: 20) {
        ResearchEntryView()
        #if os(macOS)
          Toggle("Show Tooltips", isOn: $showTooltips)
            .help("Show help when you hover over a supported control.")
            .padding()
        #endif
      }
      .padding()
    }
    .navigationTitle("General")
  }
}
