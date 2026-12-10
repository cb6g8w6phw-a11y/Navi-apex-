import SwiftUI

enum ApexGlassPalette {
    static let accent = Color(red: 0.88, green: 0.78, blue: 0.59)
    static let accentSoft = Color(red: 0.96, green: 0.89, blue: 0.75)
    static let textPrimary = Color.white.opacity(0.96)
    static let textSecondary = Color.white.opacity(0.62)
    static let backgroundTop = Color(red: 0.10, green: 0.13, blue: 0.19)
    static let backgroundBottom = Color(red: 0.025, green: 0.035, blue: 0.055)
}

struct ApexGlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 24
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [.white.opacity(0.105), .white.opacity(0.018), .clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(
                                LinearGradient(
                                    colors: [.white.opacity(0.34), .white.opacity(0.09), .white.opacity(0.035)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: .black.opacity(0.22), radius: 22, x: 0, y: 10)
            }
    }
}

struct ApexGlassIconButton: View {
    let systemName: String
    let accessibilityTitle: String
    var highlighted = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(highlighted ? ApexGlassPalette.accentSoft : ApexGlassPalette.textPrimary)
                .frame(width: 46, height: 46)
                .background {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay {
                            Circle().fill(
                                LinearGradient(
                                    colors: [.white.opacity(0.16), .white.opacity(0.025)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        }
                        .overlay {
                            Circle().stroke(.white.opacity(0.22), lineWidth: 1)
                        }
                        .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityTitle)
    }
}

struct ApexGlassBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [ApexGlassPalette.backgroundTop, ApexGlassPalette.backgroundBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [ApexGlassPalette.accent.opacity(0.13), .clear],
                center: .topTrailing,
                startRadius: 8,
                endRadius: 360
            )
            RadialGradient(
                colors: [Color(red: 0.30, green: 0.43, blue: 0.62).opacity(0.16), .clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 330
            )
        }
        .ignoresSafeArea()
    }
}
