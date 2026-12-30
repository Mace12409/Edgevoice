import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var api: APIClient
    @EnvironmentObject private var callManager: CallManager
    @State private var availability = "Available"

    private let availabilityOptions = ["Available", "Away", "Do Not Disturb"]

    private var availabilityColor: Color {
        switch availability {
        case "Away": return AppConfig.statusAmber
        case "Do Not Disturb": return .red
        default: return AppConfig.callGreen
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppConfig.bgDialer.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        profileCard
                        availabilityCard
                        signOutButton
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var profileCard: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 68, height: 68)
                    .overlay(
                        Text(String((api.currentUser?.username ?? "EV").prefix(2)).uppercased())
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                    )
                    .overlay(
                        Circle().stroke(Color.white.opacity(0.22), lineWidth: 1.5)
                    )

                Circle()
                    .fill(availabilityColor)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().stroke(AppConfig.bgDialer, lineWidth: 2.5))
            }

            VStack(spacing: 3) {
                Text(api.currentUser?.username ?? "Edge Networx User")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(api.currentUser?.email ?? "")
                    .font(.caption)
                    .foregroundStyle(.gray)
            }

            Divider().overlay(AppConfig.borderSubtle)

            HStack {
                Text("Phone Status")
                    .font(.caption)
                    .foregroundStyle(.gray)
                Spacer()
                StatusBadge(
                    text: callManager.registrationStatus,
                    color: callManager.isRegistered ? AppConfig.callGreen : AppConfig.statusAmber
                )
            }

            if let ext = api.activeSipLine?.extensionNumber {
                HStack {
                    Text("My Extension")
                        .font(.caption)
                        .foregroundStyle(.gray)
                    Spacer()
                    Text(ext)
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .padding(16)
        .edgeCard(cornerRadius: 18)
    }

    private var availabilityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Availability")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.gray)
                .padding(.horizontal, 4)

            HStack(spacing: 8) {
                ForEach(availabilityOptions, id: \.self) { option in
                    let isSelected = availability == option
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            availability = option
                        }
                    } label: {
                        Text(option)
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(isSelected ? .white : .gray)
                            .background(
                                Group {
                                    if isSelected {
                                        Capsule().fill(Color.white.opacity(0.14))
                                    }
                                }
                            )
                    }
                    .buttonStyle(ScalePressButtonStyle())
                }
            }
            .padding(4)
            .liquidGlassCapsule(tint: AppConfig.bgCard.opacity(0.5))
        }
    }

    private var signOutButton: some View {
        Button {
            api.logout()
        } label: {
            Text("Sign Out")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .liquidGlassCapsule(tint: Color.red.opacity(0.08))
        }
        .buttonStyle(ScalePressButtonStyle())
    }
}
