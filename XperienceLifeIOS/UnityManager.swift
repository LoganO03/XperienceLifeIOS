import UIKit
import UnityFramework

final class UnityManager: NSObject {
    static let shared = UnityManager()

    private var ufw: UnityFramework?
    private var isRunning = false
    private var launchOptions: [UIApplication.LaunchOptionsKey: Any]?

    // Keep a reference to your main app window so we can restore it
    private weak var hostMainWindow: UIWindow?

    private override init() {
        super.init()
    }

    // MARK: - Setup from AppDelegate

    func setLaunchOptions(_ options: [UIApplication.LaunchOptionsKey: Any]?) {
        launchOptions = options
    }

    func setHostMainWindow(_ window: UIWindow?) {
        hostMainWindow = window
    }

    // MARK: - Unity loading

    private func loadUnityFramework() -> UnityFramework? {
        if let ufw = ufw {
            return ufw
        }

        guard
            let frameworkPath = Bundle.main.privateFrameworksPath?.appending("/UnityFramework.framework"),
            let bundle = Bundle(path: frameworkPath)
        else {
            print("❌ UnityFramework not found in bundle.")
            return nil
        }

        if !bundle.isLoaded {
            bundle.load()
        }

        guard let frameworkClass = bundle.principalClass as? UnityFramework.Type else {
            print("❌ Could not load UnityFramework principal class.")
            return nil
        }

        let ufwInstance = frameworkClass.getInstance()

        // In many UAAL setups you can skip setExecuteHeader; if you re‑enable it,
        // ensure _mh_execute_header is correctly declared via Obj‑C.
        self.ufw = ufwInstance
        return ufwInstance
    }

    private func startUnityIfNeeded() {
        guard let ufw = loadUnityFramework() else {
            print("❌ UnityFramework unavailable.")
            return
        }

        if !isRunning {
            // Register as UnityFrameworkListener to receive unityDidUnload
            ufw.register(self)

            ufw.runEmbedded(
                withArgc: CommandLine.argc,
                argv: CommandLine.unsafeArgv,
                appLaunchOpts: launchOptions
            )
            isRunning = true
        }
    }

    // MARK: - Public API

    /// Send JSON config + show Unity window
    func showUnity(withConfig json: String) {
        startUnityIfNeeded()

        ufw?.sendMessageToGO(
            withName: "NativeBridge",
            functionName: "StartGameWithConfig",
            message: json
        )

        // Show Unity's window
        ufw?.showUnityWindow()
    }

    /// Optionally callable from native side if you want to explicitly unload
    func hideUnity() {
        guard let ufw = ufw else { return }

        // Ask UnityFramework to unload the runtime
        ufw.unloadApplication()
        isRunning = false

        // Hide Unity's window if still present
        if let appController = ufw.appController(),
           let unityWindow = appController.window {
            unityWindow.isHidden = true
        }

        // Restore your main SwiftUI window
        restoreHostWindow()
    }

    private func restoreHostWindow() {
        if let window = hostMainWindow {
            window.isHidden = false
            window.makeKeyAndVisible()
        } else {
            // Fallback: pick the foreground window scene
            if let scene = UIApplication.shared.connectedScenes
                .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
               let win = scene.windows.first {
                win.isHidden = false
                win.makeKeyAndVisible()
            }
        }
    }

    func sendMessage(goName: String, method: String, message: String) {
        ufw?.sendMessageToGO(
            withName: goName,
            functionName: method,
            message: message
        )
    }
}

// MARK: - UnityFrameworkListener

extension UnityManager: UnityFrameworkListener {
    func unityDidUnload(_ notification: Notification!) {
        print("✅ unityDidUnload called")
        // Unity has called Application.Unload()
        // Clean up our reference and bring native UI back
        ufw?.unregisterFrameworkListener(self)
        ufw = nil
        isRunning = false
        restoreHostWindow()
    }

    func unityDidQuit(_ notification: Notification!) {
        print("⚠️ unityDidQuit called")
    }
}
