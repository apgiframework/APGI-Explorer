import SwiftUI

/// Keeps Help and Settings available from every primary navigation stack.
struct AppNavigationActions: ViewModifier {
  var showsHelp = true
  var showsSettings = true
  @State private var showingHowToUseApp = false
  @State private var showingOnboarding = false

  func body(content: Content) -> some View {
    content
      .toolbar {
        #if os(iOS)
          ToolbarItemGroup(placement: .topBarTrailing) {
            if self.showsHelp {
              Menu {
                Button {
                  self.showingHowToUseApp = true
                } label: {
                  Label("How to use the app", systemImage: "book")
                }

                Button {
                  self.showingOnboarding = true
                } label: {
                  Label("Replay onboarding", systemImage: "sparkles")
                }
              } label: {
                Label("Help", systemImage: "questionmark.circle")
              }
              .accessibilityHint("Open the app guide or replay onboarding")
            }
            if self.showsSettings {
              NavigationLink(destination: SettingsView()) {
                Image(systemName: "gearshape")
              }
              .accessibilityLabel("Settings")
              .accessibilityHint("Open app settings")
            }
          }
        #else
          ToolbarItemGroup(placement: .primaryAction) {
            if self.showsHelp {
              NavigationLink(destination: HowToUseAppView()) {
                Label("How to use the app", systemImage: "questionmark.circle")
              }
              .accessibilityHint("Open the app guide")

              Button {
                self.showingOnboarding = true
              } label: {
                Label("Replay onboarding", systemImage: "sparkles")
              }
            }
            if self.showsSettings {
              NavigationLink(destination: SettingsView()) {
                Label("Settings", systemImage: "gearshape")
              }
              .accessibilityHint("Open app settings")
            }
          }
        #endif
      }
      .sheet(isPresented: self.$showingHowToUseApp) {
        NavigationStack {
          HowToUseAppView()
            .toolbar {
              ToolbarItem(placement: .confirmationAction) {
                Button("Done") { self.showingHowToUseApp = false }
              }
            }
        }
      }
      .sheet(isPresented: self.$showingOnboarding) {
        NavigationStack {
          OnboardingView(onFinished: { self.showingOnboarding = false })
            .environmentObject(AppState.shared)
            .toolbar {
              ToolbarItem(placement: .confirmationAction) {
                Button("Done") { self.showingOnboarding = false }
              }
            }
        }
      }
  }
}

extension View {
  func appNavigationActions(showsHelp: Bool = true, showsSettings: Bool = true) -> some View {
    self.modifier(AppNavigationActions(showsHelp: showsHelp, showsSettings: showsSettings))
  }
}
