import SwiftUI

struct DirectoryView: View {
    @EnvironmentObject private var api: APIClient
    @EnvironmentObject private var callManager: CallManager
    @State private var searchText = ""
    @State private var isLoading = false

    private var filteredContacts: [DirectoryEntry] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return api.directory }
        return api.directory.filter { entry in
            entry.displayName.lowercased().contains(q)
                || entry.extensionNumber.lowercased().contains(q)
                || (entry.department?.lowercased().contains(q) ?? false)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppConfig.bgPrimary.ignoresSafeArea()

                VStack(spacing: 14) {
                    // Liquid Glass Search Bar
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.gray)
                        TextField("Search", text: $searchText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundStyle(.white)
                        if !searchText.isEmpty {
                            Button {
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    searchText = ""
                                }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.gray)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .liquidGlassCapsule(tint: AppConfig.bgCard.opacity(0.6))
                    .padding(.horizontal, 16)

                    if isLoading && api.directory.isEmpty {
                        Spacer()
                        ProgressView().tint(.white)
                        Spacer()
                    } else if filteredContacts.isEmpty {
                        Spacer()
                        ContentUnavailableView(
                            "No Contacts",
                            systemImage: "person.crop.circle.badge.xmark",
                            description: Text("Pull down to refresh your directory.")
                        )
                        Spacer()
                    } else {
                        ScrollView {
                            VStack(spacing: 0) {
                                ForEach(Array(filteredContacts.enumerated()), id: \.element.id) { index, contact in
                                    Button {
                                        guard !contact.extensionNumber.isEmpty else { return }
                                        callManager.startOutgoingCall(
                                            to: contact.extensionNumber,
                                            displayName: contact.displayName
                                        )
                                    } label: {
                                        contactRow(contact)
                                    }
                                    .buttonStyle(ScalePressButtonStyle())

                                    if index < filteredContacts.count - 1 {
                                        Divider()
                                            .overlay(AppConfig.borderSubtle)
                                            .padding(.leading, 70)
                                    }
                                }
                            }
                            .edgeCard(cornerRadius: 20)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 16)
                        }
                        .refreshable {
                            await refresh()
                        }
                    }
                }
                .padding(.top, 4)
            }
            .navigationTitle("Contacts")
            .task {
                if api.directory.isEmpty {
                    await refresh()
                }
            }
        }
    }

    private func contactRow(_ contact: DirectoryEntry) -> some View {
        HStack(spacing: 14) {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 44, height: 44)
                .overlay(
                    Text(initials(for: contact.displayName))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                )
                .overlay(
                    Circle().stroke(Color.white.opacity(0.18), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(contact.displayName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text("Ext \(contact.extensionNumber)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.gray)
                    if let dept = contact.department, !dept.isEmpty {
                        Text("• \(dept)")
                            .font(.caption)
                            .foregroundStyle(.gray.opacity(0.8))
                            .lineLimit(1)
                    }
                }
            }

            Spacer()

            Image(systemName: "phone.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppConfig.callGreen)
                .frame(width: 36, height: 36)
                .background(AppConfig.callGreen.opacity(0.14))
                .clipShape(Circle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ").prefix(2)
        let joined = parts.compactMap { $0.first }.map(String.init).joined()
        return joined.isEmpty ? "?" : joined.uppercased()
    }

    private func refresh() async {
        isLoading = true
        defer { isLoading = false }
        try? await api.fetchDirectory(query: searchText)
    }
}
