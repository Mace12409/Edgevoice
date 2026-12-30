import SwiftUI

struct RecentsView: View {
    @EnvironmentObject private var callManager: CallManager

    var body: some View {
        NavigationStack {
            ZStack {
                AppConfig.bgPrimary.ignoresSafeArea()

                if callManager.recents.isEmpty {
                    ContentUnavailableView(
                        "No Recent Calls",
                        systemImage: "clock",
                        description: Text("Your outgoing and incoming calls will appear here.")
                    )
                } else {
                    List {
                        ForEach(callManager.recents) { record in
                            Button {
                                callManager.startOutgoingCall(to: record.handle, displayName: record.displayName)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: iconName(for: record.direction))
                                        .foregroundStyle(iconColor(for: record.direction))
                                        .frame(width: 24)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(record.displayName ?? record.handle)
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(record.direction == .missed ? .red : .white)
                                        Text(record.handle)
                                            .font(.caption)
                                            .foregroundStyle(.gray)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text(record.timestamp, style: .time)
                                            .font(.caption)
                                            .foregroundStyle(.gray)
                                        if record.durationSeconds > 0 {
                                            Text(formatDuration(record.durationSeconds))
                                                .font(.caption2.monospacedDigit())
                                                .foregroundStyle(AppConfig.accentCyan)
                                        }
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .listRowBackground(AppConfig.bgCard)
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Recents")
            .toolbar {
                if !callManager.recents.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Clear") {
                            callManager.clearRecents()
                        }
                        .foregroundStyle(AppConfig.accentCyan)
                    }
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
        case .outgoing: return .green
        case .missed: return .red
        }
    }

    private func formatDuration(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
