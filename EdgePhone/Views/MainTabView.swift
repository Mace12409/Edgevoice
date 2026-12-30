import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var api: APIClient
    @EnvironmentObject private var callManager: CallManager
    @State private var selectedTab = 1
    @State private var showFullCallScreen = false
    @Namespace private var tabNamespace

    private let tabs: [(index: Int, title: String, icon: String)] = [
        (0, "Contacts", "person.2.fill"),
        (1, "Calls", "phone.fill"),
        (2, "Settings", "gearshape.fill")
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            AppConfig.bgPrimary.ignoresSafeArea()

            Group {
                switch selectedTab {
                case 0:
                    DirectoryView()
                case 1:
                    DialerView()
                default:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 78)
            .transition(.opacity)

            if callManager.activeCallUUID != nil {
                VStack {
                    Button {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                            showFullCallScreen = true
                        }
                    } label: {
                        ActiveCallBanner()
                    }
                    .buttonStyle(ScalePressButtonStyle())
                    .padding(.horizontal)
                    .padding(.top, 8)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            floatingTabBar
                .padding(.horizontal, 28)
                .padding(.bottom, 10)
        }
        .background(AppConfig.bgPrimary.ignoresSafeArea())
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: callManager.activeCallUUID != nil)
        .onChange(of: callManager.activeCallUUID) { _, newUUID in
            withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                showFullCallScreen = (newUUID != nil && !callManager.isRingingIncoming)
            }
        }
        .onChange(of: callManager.isRingingIncoming) { _, ringing in
            withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                showFullCallScreen = (callManager.activeCallUUID != nil && !ringing)
            }
        }
        .fullScreenCover(isPresented: $showFullCallScreen) {
            ActiveCallView(isPresented: $showFullCallScreen)
                .environmentObject(callManager)
        }
    }

    private var floatingTabBar: some View {
        HStack(spacing: 6) {
            ForEach(tabs, id: \.index) { tab in
                let isSelected = selectedTab == tab.index
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                        selectedTab = tab.index
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        ZStack {
                            if isSelected {
                                Capsule()
                                    .fill(Color.white.opacity(0.16))
                                    .matchedGeometryEffect(id: "ACTIVE_TAB_PILL", in: tabNamespace)
                            }
                        }
                    )
                    .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.55))
                }
                .buttonStyle(ScalePressButtonStyle())
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .liquidGlassCapsule(tint: AppConfig.bgCard.opacity(0.45))
    }
}

private struct ActiveCallBanner: View {
    @EnvironmentObject private var callManager: CallManager

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(AppConfig.callGreen.opacity(0.2))
                .frame(width: 36, height: 36)
                .overlay(
                    Image(systemName: "phone.arrow.up.right.fill")
                        .font(.subheadline)
                        .foregroundStyle(AppConfig.callGreen)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(callManager.activeCallHandle ?? "Active Call")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Text(formatDuration(callManager.callDurationSeconds))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(AppConfig.callGreen)
            }

            Spacer()

            Button {
                callManager.toggleMute()
            } label: {
                Image(systemName: callManager.isMuted ? "mic.slash.fill" : "mic.fill")
                    .foregroundStyle(callManager.isMuted ? .red : .white)
                    .padding(9)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Circle())
            }

            Button {
                callManager.toggleSpeaker()
            } label: {
                Image(systemName: callManager.isSpeakerOn ? "speaker.wave.3.fill" : "speaker.wave.1.fill")
                    .foregroundStyle(callManager.isSpeakerOn ? .white : .gray)
                    .padding(9)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Circle())
            }

            Button {
                callManager.endActiveCall()
            } label: {
                Image(systemName: "phone.down.fill")
                    .foregroundStyle(.white)
                    .padding(9)
                    .background(Color.red)
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCapsule(tint: AppConfig.bgCard.opacity(0.65))
    }

    private func formatDuration(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
