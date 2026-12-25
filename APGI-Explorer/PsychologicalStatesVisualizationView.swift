import Charts
import SwiftUI

/// A map of editorial illustration coordinates, not the APGI dynamical phase space.
struct PsychologicalStatesVisualizationView: View {
  @StateObject private var stateModel = StateModel()
  @State private var selectedState: PsychologicalState?
  @State private var searchText = ""

  private var filteredStates: [PsychologicalState] {
    stateModel.states.filter {
      searchText.isEmpty || $0.name.localizedCaseInsensitiveContains(searchText)
    }.sorted { $0.name < $1.name }
  }

  var body: some View {
    GeometryReader { geometry in
      if geometry.size.width >= 900 {
        HStack(alignment: .top, spacing: 24) {
          mapPanel
          detailPanel.frame(width: min(420, geometry.size.width * 0.4))
        }
      } else {
        ScrollView {
          VStack(spacing: 24) {
            mapPanel.frame(minHeight: 520)
            detailPanel.frame(minHeight: 480)
          }
        }
      }
    }
    .padding()
    .navigationTitle("State illustrations")
  }

  private var mapPanel: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Illustration map").font(.title2.weight(.semibold))
      Text(ScientificProvenance.illustrationNotice)
        .font(.caption).foregroundStyle(.secondary)
      Chart(filteredStates) { state in
        PointMark(
          x: .value("Prioritisation (illustration units)", state.parameters.precision.task.value),
          y: .value("Attention adjustment (%)", state.parameters.threshold.adjustment)
        )
        .foregroundStyle(state.id == selectedState?.id ? Color.accentColor : Color.secondary)
        .symbolSize(state.id == selectedState?.id ? 100 : 40)
        .accessibilityLabel(state.name)
        .accessibilityValue("Prioritisation \(state.parameters.precision.task.value) illustration units; attention adjustment \(state.parameters.threshold.adjustment) percent")
      }
      .chartXAxisLabel("Prioritisation (illustration units)")
      .chartYAxisLabel("Attention adjustment (%)")
      .frame(minHeight: 260)
      TextField("Find an illustration", text: $searchText)
        .textFieldStyle(.roundedBorder)
        .accessibilityLabel("Find an illustration")
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 8) {
          ForEach(filteredStates) { state in
            Button { selectedState = state } label: {
              HStack {
                Text(state.name)
                Spacer()
                if selectedState?.id == state.id {
                  Image(systemName: "checkmark").accessibilityLabel("Selected")
                }
              }
              .padding(8)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
          if filteredStates.isEmpty { Text("No illustrations match your search.") }
        }
      }
      .frame(minHeight: 150, maxHeight: 220)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder private var detailPanel: some View {
    if let selectedState {
      StateDetailView(state: selectedState)
    } else {
      VStack(alignment: .leading, spacing: 12) {
        Text("Choose an illustration").font(.headline)
        Text("Select a name below the map to inspect its original values and units. The axes preserve the sign of each adjustment.")
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .padding()
    }
  }
}

#Preview {
  PsychologicalStatesVisualizationView().frame(width: 1200, height: 800)
}
