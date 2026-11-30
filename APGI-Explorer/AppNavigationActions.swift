import SwiftUI

/// Keeps Help and Settings available from every primary navigation stack.
struct AppNavigationActions: ViewModifier {
  var showsHelp = true
  var showsSettings = true

  func body(content: Content) -> some View {
    content
      .toolbar {
        #if os(iOS)
          ToolbarItemGroup(placement: .topBarTrailing) {
            if self.showsHelp {
              NavigationLink(destination: HowToUseAppView()) {
                Image(systemName: "questionmark.circle")
              }
              .accessibilityLabel("How to use the app")
              .accessibilityHint("Open the app guide")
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
  }
}

extension View {
  func appNavigationActions(showsHelp: Bool = true, showsSettings: Bool = true) -> some View {
    self.modifier(AppNavigationActions(showsHelp: showsHelp, showsSettings: showsSettings))
  }
}
