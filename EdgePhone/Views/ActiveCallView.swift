import SwiftUI

struct ActiveCallView: View {
    @EnvironmentObject private var callManager: CallManager
    @Binding var isPresented: Bool
    @State private var showKeypad = false

    private let dtmfKeys: [[String]] = [
        ["1", "2", "3"],
        ["4", "5", "6"],
        ["7", "8", "9"],
        ["*", "0", "#"]
    ]

    private var callerTitle: String {
        callManager.activeCallHandle ?? "Unknown Caller"
    }

    private var callerInitials: String {
        String(callerTitle.prefix(2)).uppercased()
    }

    var body: some View {
        ZStack {
            AppConfig.bgPrimary.ignoresSafeArea()

            VStack(spacing: 24) {
                HStack {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            isPresented = false
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .liquidGlassCapsule()
                    }
                    .buttonStyle(ScalePressButtonStyle())

                    Spacer()

                    HStack(spacing: 6) {
                        Circle()
                            .fill(AppConfig.callGreen)
                            .frame(width: 8, height: 8)
                        Text("Edge Voice")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.gray)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .liquidGlassCapsule()

                    Spacer()
                    Spacer().frame(width: 40)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer()

                // Caller Info
                VStack(spacing: 14) {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 96, height: 96)
                        .overlay(
                            Text(callerInitials)
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        )
                        .overlay(
                            Circle().stroke(Color.white.opacity(0.22), lineWidth: 1.5)
                        )

                    Text(callerTitle)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Text(callManager.isOnHold ? "On Hold" : formatDuration(callManager.callDurationSeconds))
                        .font(.title3.monospacedDigit().weight(.medium))
                        .foregroundStyle(callManager.isOnHold ? AppConfig.statusAmber : AppConfig.callGreen)
                        .contentTransition(.numericText())
                }

                if showKeypad {
                    VStack(spacing: 12) {
                        ForEach(dtmfKeys, id: \.self) { row in
                            HStack(spacing: 20) {
                                ForEach(row, id: \.self) { digit in
                                    Button {
                                        callManager.sendDTMF(digit)
                                    } label: {
                                        Text(digit)
                                            .font(.title2.weight(.medium))
                                            .frame(width: 66, height: 66)
                                            .foregroundStyle(.white)
                                            .liquidGlassCapsule(tint: AppConfig.bgCardElevated.opacity(0.6))
                                    }
                                    .buttonStyle(ScalePressButtonStyle())
                                }
                            }
                        }
                    }
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
                } else {
                    Spacer()
                }

                // Jabber-style Liquid Glass Call Controls
                VStack(spacing: 24) {
                    HStack(spacing: 20) {
                        callControlButton(
                            icon: callManager.isMuted ? "mic.slash.fill" : "mic.fill",
                            label: "Mute",
                            isActive: callManager.isMuted
                        ) {
                            callManager.toggleMute()
                        }

                        callControlButton(
                            icon: "circle.grid.3x3.fill",
                            label: "Keypad",
                            isActive: showKeypad
                        ) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                showKeypad.toggle()
                            }
                        }

                        callControlButton(
                            icon: callManager.isSpeakerOn ? "speaker.wave.3.fill" : "speaker.wave.1.fill",
                            label: "Speaker",
                            isActive: callManager.isSpeakerOn
                        ) {
                            callManager.toggleSpeaker()
                        }

                        callControlButton(
                            icon: callManager.isOnHold ? "play.fill" : "pause.fill",
                            label: callManager.isOnHold ? "Resume" : "Hold",
                            isActive: callManager.isOnHold
                        ) {
                            callManager.toggleHold()
                        }
                    }

                    Button {
                        callManager.endActiveCall()
                    } label: {
                        Image(systemName: "phone.down.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .frame(width: 78, height: 78)
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .clipShape(Circle())
                            .shadow(color: Color.red.opacity(0.45), radius: 16, y: 6)
                    }
                    .buttonStyle(ScalePressButtonStyle())
                }
                .padding(.bottom, 32)
            }
        }
    }

    private func callControlButton(icon: String, label: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .frame(width: 64, height: 64)
                    .foregroundStyle(isActive ? Color.black : Color.white)
                    .background(
                        Group {
                            if isActive {
                                Circle().fill(Color.white)
                            } else {
                                Circle().fill(.ultraThinMaterial)
                            }
                        }
                    )
                    .clipShape(Circle())
                    .overlay(
                        Circle().stroke(Color.white.opacity(isActive ? 0 : 0.22), lineWidth: 1)
                    )

                Text(label)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.gray)
            }
        }
        .buttonStyle(ScalePressButtonStyle())
    }

    private func formatDuration(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
