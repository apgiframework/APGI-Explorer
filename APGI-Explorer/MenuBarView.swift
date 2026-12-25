#if os(macOS)
  import AppKit
  import SwiftUI

  struct MenuBarView: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
      Button("Open Main Window") {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
      }
      Divider()
      Button("Quit") {
        NSApp.terminate(nil)
      }
    }
  }
#endif
