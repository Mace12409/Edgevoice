import SwiftUI

struct DialerView: View {
    @EnvironmentObject private var api: APIClient
    @EnvironmentObject private var callManager: CallManager
    @State private var number = ""
    @State private var mode: CallsMode = .keypad
    @Namespace private var segmentNamespace

    private enum CallsMode {
        case recents
        case keypad
    }

    private let keys: [[String]] = [
        ["1", "2", "3"],
        ["4", "5", "6"],
        ["7", "8", "9"],
        ["*", "0", "#"]
    ]

    private var userInitials: String {
        let name = api.currentUser?.username ?? "EP"
        return String(name.prefix(2)).uppercased()
    }

    var body: some View {
        ZStack {
            AppConfig.bgDialer.ignoresSafeArea()

            VStack(spacing: 14) {
                topHeader
                statusIndicator

                if mode == .keypad {
                    if callManager.isRegistered {
                        keypadContent
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    } else {
                        registeringView
                            .transition(.opacity)
                    }
                } else {
                    RecentsEmbeddedList()
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
            .padding(.top, 8)
        }
    }

    private var topHeader: some View {
        ZStack {
            HStack {
                ZStack(alignment: .bottomTrailing) {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 40, height: 40)
                        .overlay(
                            Text(userInitials)
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                        )
                        .overlay(
                            Circle().stroke(Color.white.opacity(0.22), lineWidth: 1)
                        )

                    Circle()
                        .fill(AppConfig.callGreen)
                        .frame(width: 11, height: 11)
                        .overlay(
                            Circle().stroke(AppConfig.bgDialer, lineWidth: 2)
                        )
                }

                Spacer()
            }

            HStack(spacing: 0) {
                segmentButton(title: "Recents", target: .recents)
                segmentButton(title: "Keypad", target: .keypad)
            }
            .padding(3)
            .liquidGlassCapsule(tint: AppConfig.bgCard.opacity(0.55))
        }
        .padding(.horizontal, 20)
    }

    private func segmentButton(title: String, target: CallsMode) -> some View {
        let active = mode == target
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                mode = target
            }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(active ? .white : .gray)
                .padding(.horizontal, 20)
                .padding(.vertical, 7)
                .background(
                    ZStack {
                        if active {
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                                .matchedGeometryEffect(id: "CALLS_SEGMENT", in: segmentNamespace)
                        }
                    }
                )
        }
        .buttonStyle(.plain)
    }

    private var statusIndicator: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(callManager.isRegistered ? AppConfig.callGreen : AppConfig.statusAmber)
                .frame(width: 9, height: 9)
                .shadow(color: (callManager.isRegistered ? AppConfig.callGreen : AppConfig.statusAmber).opacity(0.6), radius: 4)

            Text(callManager.isRegistered ? "Registered" : callManager.registrationStatus)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.9))

            if let line = api.activeSipLine {
                Text("• Ext \(line.extensionNumber)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.gray)
            }
        }
    }

    private var registeringView: some View {
        VStack(spacing: 16) {
            Spacer()

            ProgressView()
                .controlSize(.large)
                .tint(.white)

            Text("Phone service registering...")
                .font(.headline.weight(.medium))
                .foregroundStyle(.white)

            if callManager.registrationStatus.lowercased().contains("failed") {
                Text(callManager.registrationStatus)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Button {
                    if let line = api.activeSipLine {
                        callManager.configureSIPAccount(line: line)
                    } else {
                        Task { try? await api.fetchServices() }
                    }
                } label: {
                    Text("Retry")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .liquidGlassCapsule()
                }
                .buttonStyle(ScalePressButtonStyle())
            }

            Spacer()
        }
    }

    private var keypadContent: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 4)

            Text(number.isEmpty ? " " : number)
                .font(.system(size: 36, weight: .regular, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 44)
                .padding(.horizontal, 24)
                .contentTransition(.numericText())

            VStack(spacing: 16) {
                ForEach(keys, id: \.self) { row in
                    HStack(spacing: 24) {
                        ForEach(row, id: \.self) { digit in
                            Button {
                                withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                                    number.append(digit)
                                }
                                if callManager.activeCallUUID != nil {
                                    callManager.sendDTMF(digit)
                                }
                            } label: {
                                Text(digit)
                                    .font(.system(size: 30, weight: .regular))
                                    .frame(width: 78, height: 78)
                                    .foregroundStyle(.white)
                                    .liquidGlassCapsule(tint: AppConfig.bgCardElevated.opacity(0.55))
                            }
                            .buttonStyle(ScalePressButtonStyle())
                        }
                    }
                }
            }

            HStack(spacing: 24) {
                Button {
                    if !number.isEmpty {
                        withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                            number.removeLast()
                        }
                    }
                } label: {
                    Image(systemName: "delete.left.fill")
                        .font(.title2)
                        .frame(width: 78, height: 78)
                        .foregroundStyle(number.isEmpty ? .gray.opacity(0.3) : .gray)
                }
                .buttonStyle(ScalePressButtonStyle())
                .disabled(number.isEmpty)

                Button {
                    if callManager.activeCallUUID != nil {
                        callManager.endActiveCall()
                    } else if !number.isEmpty {
                        let dialed = number
                        number = ""
                        callManager.startOutgoingCall(to: dialed)
                    }
                } label: {
                    Image(systemName: callManager.activeCallUUID != nil ? "phone.down.fill" : "phone.fill")
                        .font(.system(size: 28, weight: .semibold))
                        .frame(width: 78, height: 78)
                        .background(callManager.activeCallUUID != nil ? Color.red : AppConfig.callGreen)
                        .foregroundStyle(.white)
                        .clipShape(Circle())
                        .shadow(color: (callManager.activeCallUUID != nil ? Color.red : AppConfig.callGreen).opacity(0.4), radius: 14, y: 5)
                }
                .buttonStyle(ScalePressButtonStyle())

                Spacer().frame(width: 78, height: 78)
            }

            Spacer(minLength: 8)
        }
    }
}

private struct RecentsEmbeddedList: View {
    @EnvironmentObject private var callManager: CallManager

    var body: some View {
        VStack(spacing: 10) {
            if callManager.recents.isEmpty {
                Spacer()
                ContentUnavailableView(
                    "No Recent Calls",
                    systemImage: "clock",
                    description: Text("Your incoming and outgoing calls will appear here.")
                )
                Spacer()
            } else {
                HStack {
                    Text("\(callManager.recents.count) Calls")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.gray)
                    Spacer()
                    Button("Clear") {
                        callManager.clearRecents()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppConfig.accentCyan)
                }
                .padding(.horizontal, 20)

                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(callManager.recents) { record in
                            Button {
                                callManager.startOutgoingCall(to: record.handle, displayName: record.displayName)
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(iconColor(for: record.direction).opacity(0.16))
                                        .frame(width: 38, height: 38)
                                        .overlay(
                                            Image(systemName: iconName(for: record.direction))
                                                .font(.subheadline)
                                                .foregroundStyle(iconColor(for: record.direction))
                                        )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(record.displayName ?? record.handle)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(record.direction == .missed ? .red : .white)
                                        Text(record.handle)
                                            .font(.caption)
                                            .foregroundStyle(.gray)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(record.timestamp, style: .time)
                                            .font(.caption)
                                            .foregroundStyle(.gray)
                                        if record.durationSeconds > 0 {
                                            Text(formatDuration(record.durationSeconds))
                                                .font(.caption2.monospacedDigit())
                                                .foregroundStyle(.gray)
                                        }
                                    }
                                }
                                .padding(12)
                                .edgeCard(cornerRadius: 14)
                            }
                            .buttonStyle(ScalePressButtonStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
        }
    }

    private func iconName(for direction: CallDirection) -> String {
        switch direction {
        case .incoming: return "phone.arrow.down.left.fill"
        case .outgoing: return "phone.arrow.up.right.fill"
        case .missed: return "phone.down.fill"
        }
    }

    private func iconColor(for direction: CallDirection) -> Color {
        switch direction {
        case .incoming: return AppConfig.accentCyan
        case .outgoing: return AppConfig.callGreen
        case .missed: return .red
        }
    }

    private func formatDuration(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
