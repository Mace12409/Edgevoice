import SwiftUI

@main
struct EdgePhoneApp: App {
    @StateObject private var api = APIClient.shared
    @StateObject private var callManager = CallManager.shared

    var body: some Scene {
        WindowGroup {
            Group {
                if api.isAuthenticated {
                    if api.isCheckingAccount {
                        ZStack {
                            Color.black.ignoresSafeArea()
                            VStack(spacing: 16) {
                                EdgeLogoView(size: 72)
                                ProgressView().tint(AppConfig.accentCyan)
                            }
                        }
                    } else if api.needsEdgeVoiceSetup {
                        EdgeVoiceOnboardingView()
                    } else {
                        MainTabView()
                    }
                } else {
                    LoginView()
                }
            }
            .preferredColorScheme(.dark)
            .environmentObject(api)
            .environmentObject(callManager)
        }
    }
}
