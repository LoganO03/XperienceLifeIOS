import SwiftUI

@main
struct XperienceLifeIOSApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            Start()   // your root view
        }
    }
}
