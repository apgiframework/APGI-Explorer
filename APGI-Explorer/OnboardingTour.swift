import SwiftUI

enum TourTarget {
  case navigation
  case search
  case sidebar
  case glossary
  case settings
}

struct TourStep: Identifiable {
  let id = UUID()
  let target: TourTarget
  let title: String
  let description: String
  let position: Position
  let highlightColor: Color

  enum Position {
    case above
    case below
    case left
    case right
  }
}

let tourSteps: [TourStep] = [
  TourStep(
    target: .navigation,
    title: "Main Navigation",
    description: "Easily switch between key sections: take the assessment, "
      + "explore psychological states, view your saved profiles, and access settings.",
    position: .below,
    highlightColor: .blue
  ),
  TourStep(
    target: .search,
    title: "Advanced Search",
    description: "Quickly find specific psychological states by name, description, "
      + "or illustration fields. Use filters to narrow down results based on your interests.",
    position: .below,
    highlightColor: .purple
  ),
  TourStep(
    target: .sidebar,
    title: "State Explorer",
    description: "Browse through our comprehensive library of psychological states. "
      + "Each card is an unreviewed illustration—open it to see the original coordinates and their limits.",
    position: .right,
    highlightColor: .teal
  ),
  TourStep(
    target: .glossary,
    title: "Illustration coordinates",
    description: "Explore the library’s illustrative coordinates and units, including "
      + "their limitations. These do not measure APGI model parameters.",
    position: .above,
    highlightColor: .indigo
  ),
  TourStep(
    target: .settings,
    title: "Your Profile Hub",
    description: "Manage your assessment history, saved states, comparison tools, "
      + "and app preferences—all in one convenient location.",
    position: .below,
    highlightColor: .green
  ),
  TourStep(
    target: .settings,
    title: "Comparison Tools",
    description:
      "Compare multiple profiles side-by-side to compare your self-reported answers over time. No cognitive change is inferred.",
    position: .left,
    highlightColor: .orange
  )
]
