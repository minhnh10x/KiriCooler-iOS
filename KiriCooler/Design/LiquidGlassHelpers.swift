import SwiftUI

// MARK: - iOS 26 Liquid Glass Modifiers (with graceful iOS 16–18 Material fallback)

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 26
    var tint: Color? = nil
    var interactive: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(resolvedGlass, in: shape)
        } else {
            content
                .background(
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        if let tint = tint {
                            shape.fill(tint.opacity(colorScheme == .dark ? 0.16 : 0.10))
                        }
                    }
                )
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.28 : 0.65),
                                Color.white.opacity(colorScheme == .dark ? 0.06 : 0.15)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                )
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.07),
                    radius: 14,
                    y: 6
                )
        }
    }

    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var glass: Glass = .regular
        if let tint = tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
}

struct LiquidGlassCircleModifier: ViewModifier {
    var tint: Color? = nil
    var interactive: Bool = true

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(resolvedGlass, in: Circle())
        } else {
            content
                .background(
                    Circle()
                        .fill(tint != nil ? AnyShapeStyle(tint!) : AnyShapeStyle(.ultraThinMaterial))
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            Color.white.opacity(colorScheme == .dark ? 0.24 : 0.55),
                            lineWidth: 0.8
                        )
                )
        }
    }

    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var glass: Glass = .regular
        if let tint = tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    var tint: Color? = nil
    var interactive: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(resolvedGlass, in: Capsule())
        } else {
            content
                .background(
                    Capsule()
                        .fill(tint != nil ? AnyShapeStyle(tint!.opacity(0.2)) : AnyShapeStyle(.ultraThinMaterial))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.22 : 0.5), lineWidth: 0.8)
                )
        }
    }

    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var glass: Glass = .regular
        if let tint = tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
}

/// Wraps grouped glass controls in Apple's native `GlassEffectContainer` on iOS 26+.
struct AdaptiveGlassContainer<Content: View>: View {
    let spacing: CGFloat
    let content: () -> Content

    init(spacing: CGFloat = 14, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

extension View {
    func liquidGlassCard(
        cornerRadius: CGFloat = 26,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }

    func liquidGlassCircle(
        tint: Color? = nil,
        interactive: Bool = true
    ) -> some View {
        modifier(LiquidGlassCircleModifier(tint: tint, interactive: interactive))
    }

    func liquidGlassCapsule(
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint, interactive: interactive))
    }

    @ViewBuilder
    func adaptiveGlassButton(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            if prominent {
                self.buttonStyle(.borderedProminent)
            } else {
                self.buttonStyle(.bordered)
            }
        }
    }
}

// MARK: - Ambient Thermal Backdrop (gives Liquid Glass rich light to refract)

struct ThermalAmbientBackdrop: View {
    let isConnected: Bool
    let isPoweredOn: Bool
    let temperatureC: Int
    let isOverclock: Bool
    let rgbStatus: RGBStatus

    @Environment(\.colorScheme) private var colorScheme

    private var primaryOrbColor: Color {
        guard isConnected && isPoweredOn else {
            return colorScheme == .dark
                ? Color(red: 0.14, green: 0.24, blue: 0.44)
                : Color(red: 0.62, green: 0.78, blue: 0.98)
        }
        if isOverclock {
            return Color(red: 0.0, green: 0.74, blue: 1.0)
        }
        if temperatureC <= 0 {
            return Color(red: 0.12, green: 0.76, blue: 1.0)
        } else if temperatureC <= 12 {
            return Color(red: 0.16, green: 0.56, blue: 0.98)
        } else {
            return Color(red: 0.26, green: 0.46, blue: 0.92)
        }
    }

    private var secondaryOrbColor: Color {
        guard isConnected else {
            return colorScheme == .dark
                ? Color(red: 0.20, green: 0.15, blue: 0.36)
                : Color(red: 0.78, green: 0.74, blue: 0.98)
        }
        if isOverclock {
            return Color(red: 1.0, green: 0.45, blue: 0.18)
        }
        if !rgbStatus.isLightsOff && rgbStatus.mode.usesCustomColor {
            return rgbStatus.color.swiftUIColor
        }
        return Color(red: 0.38, green: 0.28, blue: 0.94)
    }

    private var baseColors: [Color] {
        if colorScheme == .dark {
            return [
                Color(red: 0.04, green: 0.07, blue: 0.14),
                Color(red: 0.05, green: 0.08, blue: 0.16),
                Color(red: 0.03, green: 0.05, blue: 0.10)
            ]
        } else {
            return [
                Color(red: 0.90, green: 0.95, blue: 1.00),
                Color(red: 0.94, green: 0.96, blue: 0.99),
                Color(red: 0.89, green: 0.93, blue: 0.99)
            ]
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: baseColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Top-left frost / thermal orb
                Circle()
                    .fill(primaryOrbColor.opacity(colorScheme == .dark ? 0.34 : 0.30))
                    .frame(width: geo.size.width * 0.95, height: geo.size.width * 0.95)
                    .blur(radius: 90)
                    .offset(x: -geo.size.width * 0.28, y: -geo.size.height * 0.18)

                // Mid-right accent / RGB orb
                Circle()
                    .fill(secondaryOrbColor.opacity(colorScheme == .dark ? 0.26 : 0.22))
                    .frame(width: geo.size.width * 0.85, height: geo.size.width * 0.85)
                    .blur(radius: 95)
                    .offset(x: geo.size.width * 0.34, y: geo.size.height * 0.12)

                // Bottom glacial glow
                Circle()
                    .fill(Color.cyan.opacity(colorScheme == .dark ? 0.18 : 0.18))
                    .frame(width: geo.size.width * 0.80, height: geo.size.width * 0.80)
                    .blur(radius: 100)
                    .offset(x: -geo.size.width * 0.10, y: geo.size.height * 0.44)
            }
            .animation(.easeInOut(duration: 0.7), value: primaryOrbColor)
            .animation(.easeInOut(duration: 0.7), value: secondaryOrbColor)
        }
        .ignoresSafeArea()
    }
}
