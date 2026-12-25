import SwiftUI

struct ChartsSettingsView: View {
  @AppStorage("defaultComparisonMode") private var comparisonMode = ComparisonMode.radar
  @AppStorage("showChartGrid") private var showChartGrid = true

  var body: some View {
    Form {
      Section("Compare") {
        Picker("Comparison view", selection: $comparisonMode) {
          ForEach(ComparisonMode.allCases) { mode in
            Label(mode.rawValue, systemImage: mode.icon).tag(mode)
          }
        }
        Toggle("Show radar grid", isOn: $showChartGrid)
        Text("The Compare tab remembers your last selection. The radar grid also applies to quiz results.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
    .navigationTitle("Charts")
  }
}
