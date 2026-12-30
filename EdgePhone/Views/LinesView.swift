import SwiftUI

struct LinesView: View {
    @EnvironmentObject private var api: APIClient
    @EnvironmentObject private var callManager: CallManager

    private var totalServices: Int {
        api.sipLines.count + api.cucmDevices.count + api.blocks.count
    }

    private var activeEndpoints: Int {
        let regCucm = api.cucmDevices.filter { ($0.status ?? "").lowercased() == "registered" }.count
        let enabledBlocks = api.blocks.filter { $0.enabled }.count
        return api.sipLines.count + regCucm + enabledBlocks
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppConfig.bgPrimary.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("EDGE NETWORX")
                                .font(.caption.weight(.bold))
                                .tracking(1.2)
                                .foregroundStyle(AppConfig.accentCyan)
                            Text("Welcome back, \(api.currentUser?.username ?? "User")")
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                        }

                        HStack(spacing: 10) {
                            statCard(value: "\(totalServices)", label: "Services")
                            statCard(value: "\(api.tickets.count)", label: "Tickets")
                            statCard(value: "\(activeEndpoints)", label: "Endpoints")
                        }

                        VStack(alignment: .leading, spacing: 0) {
                            HStack {
                                Text("Your Services")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text("\(totalServices) results")
                                    .font(.caption)
                                    .foregroundStyle(.gray)
                                Spacer()
                            }
                            .padding(16)

                            Divider().overlay(AppConfig.borderSubtle)

                            if totalServices == 0 {
                                Text("No SIP lines, CUCM devices, or blocks assigned.")
                                    .font(.subheadline)
                                    .foregroundStyle(.gray)
                                    .padding(16)
                            } else {
                                ForEach(api.sipLines) { line in
                                    Button {
                                        api.selectedSipLineId = line.id
                                        callManager.configureSIPAccount(line: line)
                                    } label: {
                                        serviceRow(
                                            icon: "phone.connection.fill",
                                            iconColor: AppConfig.accentCyan,
                                            title: line.name,
                                            identifier: line.extensionNumber,
                                            subtitle: "SIP Line • \(line.host):\(line.port)",
                                            badgeText: api.activeSipLine?.id == line.id ? "Active" : "SIP",
                                            badgeColor: api.activeSipLine?.id == line.id ? AppConfig.callGreen : AppConfig.accentCyan
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    Divider().overlay(AppConfig.borderSubtle)
                                }

                                ForEach(api.cucmDevices) { device in
                                    let isReg = (device.status ?? "").lowercased() == "registered"
                                    serviceRow(
                                        icon: "phone.fill",
                                        iconColor: AppConfig.accentBlue,
                                        title: device.name,
                                        identifier: device.extensionNumber,
                                        subtitle: "CUCM Device • \(device.model ?? "IP Phone")",
                                        badgeText: device.status ?? "Unknown",
                                        badgeColor: isReg ? AppConfig.callGreen : AppConfig.statusAmber
                                    )
                                    Divider().overlay(AppConfig.borderSubtle)
                                }

                                ForEach(api.blocks) { block in
                                    serviceRow(
                                        icon: "phone.badge.waveform.fill",
                                        iconColor: .white,
                                        title: block.prefix,
                                        identifier: block.label,
                                        subtitle: "IAX Block • \(block.host ?? "pbx.edgenetworx.org")",
                                        badgeText: block.enabled ? "Enabled" : "Disabled",
                                        badgeColor: block.enabled ? AppConfig.callGreen : .red
                                    )
                                }
                            }
                        }
                        .edgeCard(cornerRadius: 16)
                    }
                    .padding(16)
                }
                .refreshable {
                    try? await api.fetchServices()
                }
            }
            .navigationTitle("Services")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func statCard(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption)
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .edgeCard(cornerRadius: 14)
    }

    private func serviceRow(
        icon: String,
        iconColor: Color,
        title: String,
        identifier: String?,
        subtitle: String,
        badgeText: String,
        badgeColor: Color
    ) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(iconColor.opacity(0.16))
                .frame(width: 38, height: 38)
                .overlay(
                    Image(systemName: icon)
                        .font(.subheadline)
                        .foregroundStyle(iconColor)
                )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    if let identifier, !identifier.isEmpty {
                        Text("(\(identifier))")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppConfig.accentCyan)
                    }
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.gray)
                    .lineLimit(1)
            }

            Spacer()

            StatusBadge(text: badgeText, color: badgeColor)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
