import SwiftUI
import AppKit

@main
struct VCFQRGeneratorApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .onAppear {
                    // Ensure bundle identifier is set for window tab indexing
                    if Bundle.main.bundleIdentifier == nil {
                        Bundle.main.setValue("com.pixelancer.vcfqrgenerator",
                                             forKeyPath: "CFBundleIdentifier")
                    }
                    NSApp.activate(ignoringOtherApps: true)
                    appState.loadRecentFiles()
                    appState.loadSavedSchemes()
                }
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 560, height: 640)
    }
}
