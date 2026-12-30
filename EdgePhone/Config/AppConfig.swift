import Foundation
import SwiftUI
import UIKit

enum AppConfig {
    static let baseURL = URL(string: "https://edgenetworx.org/api/mobile")!
    static let appName = "Edge Voice"

    // Tailwind gray-950 / gray-900 / gray-800 neutral dark palette
    static let bgPrimary = Color(red: 0.012, green: 0.027, blue: 0.071)     // #030712 (gray-950)
    static let bgDialer = Color(red: 0.012, green: 0.027, blue: 0.071)      // #030712 (gray-950)
    static let bgCard = Color(red: 0.067, green: 0.094, blue: 0.153)        // #111827 (gray-900)
    static let bgCardElevated = Color(red: 0.122, green: 0.161, blue: 0.216)// #1F2937 (gray-800)
    static let borderSubtle = Color.white.opacity(0.10)

    static let accentCyan = Color(red: 0.082, green: 0.678, blue: 0.976)    // #15ADF9
    static let accentBlue = Color(red: 0.145, green: 0.388, blue: 0.922)    // #2563EB
    static let callGreen = Color(red: 0.133, green: 0.773, blue: 0.369)     // #22C55E
    static let statusAmber = Color(red: 0.851, green: 0.467, blue: 0.024)   // #D97706
}

// MARK: - Edge Networx Logo

struct EdgeLogoView: View {
    var size: CGFloat = 76

    private var logoImage: UIImage? {
        guard let url = Bundle.module.url(forResource: "edge-networx-logo", withExtension: "png") else {
            return nil
        }
        return UIImage(contentsOfFile: url.path)
    }

    var body: some View {
        Group {
            if let uiImage = logoImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "phone.connection.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Apple Liquid Glass & Card Modifiers

struct EdgeCardStyle: ViewModifier {
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .background(AppConfig.bgCard.opacity(0.85))
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.18), Color.white.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    var tint: Color = .clear

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(tint)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.14), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            )
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.38),
                                Color.white.opacity(0.08),
                                Color.white.opacity(0.18)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
    }
}

struct ScalePressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

extension View {
    func edgeCard(cornerRadius: CGFloat = 16) -> some View {
        modifier(EdgeCardStyle(cornerRadius: cornerRadius))
    }

    func liquidGlassCapsule(tint: Color = Color.white.opacity(0.04)) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint))
    }
}

struct StatusBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.18))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(color.opacity(0.35), lineWidth: 1)
            )
    }
}
