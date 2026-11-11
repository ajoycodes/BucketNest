import SwiftUI
import UIKit
import GoogleSignIn

@main
struct BucketNestApp: App {
    private let firebase: FirebaseSetup.Mode

    init() {
        firebase = FirebaseSetup.configure()
        Self.styleNavigationBars()
    }

    /// Centred, regular-weight inline titles, as in the Pearl look.
    private static func styleNavigationBars() {
        let ink = UIColor(Color.ink)
        let bar = UINavigationBar.appearance()
        bar.titleTextAttributes = [.font: UIFont.display(.headline, weight: .regular, size: 19), .foregroundColor: ink]
        bar.largeTitleTextAttributes = [.font: UIFont.display(.largeTitle, weight: .regular), .foregroundColor: ink]
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if firebase == .notConfigured {
                    SetupNeededView()
                } else {
                    RootView()
                }
            }
            .tint(Color.ink)
            // Google's account chooser hands control back through the app's URL scheme.
            .onOpenURL { GIDSignIn.sharedInstance.handle($0) }
        }
    }
}
