import SwiftUI

// MARK: - Surface Card

struct NutriCard<Content: View>: View {
    let padding: CGFloat
    @ViewBuilder let content: () -> Content

    init(padding: CGFloat = 16, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .background(NutriTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: NutriTheme.cornerRadiusLarge, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: NutriTheme.cornerRadiusLarge, style: .continuous)
                    .strokeBorder(NutriTheme.border, lineWidth: 1)
            )
    }
}

// MARK: - Circular Progress Ring

struct ProgressRingView: View {
    let progress: Double
    let color: Color
    let lineWidth: CGFloat
    var trackColor: Color = Color.secondary.opacity(0.14)

    private var clamped: Double {
        min(max(progress, 0), 1.0)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.55, dampingFraction: 0.82), value: clamped)
        }
    }
}

// MARK: - Data Source & Confidence Badges

struct DataSourceBadge: View {
    let source: NutritionDataSource

    private var tint: Color {
        switch source {
        case .aiEstimate: return NutriTheme.primary
        case .usdaReference: return NutriTheme.proteinColor
        case .openFoodFacts: return NutriTheme.carbsColor
        case .customFood: return NutriTheme.sugarColor
        case .manual: return .secondary
        }
    }

    private var icon: String {
        switch source {
        case .aiEstimate: return "sparkles"
        case .usdaReference: return "book.closed.fill"
        case .openFoodFacts: return "barcode"
        case .customFood: return "star.fill"
        case .manual: return "pencil"
        }
    }

    var body: some View {
        Label(source.badgeLabel, systemImage: icon)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.12))
            .clipShape(Capsule())
    }
}

struct ConfidenceBadge: View {
    let confidence: Double

    private var percent: Int { Int((min(max(confidence, 0), 1) * 100).rounded()) }

    private var tint: Color {
        switch confidence {
        case 0.8...: return NutriTheme.primary
        case 0.6..<0.8: return NutriTheme.carbsColor
        default: return NutriTheme.warningColor
        }
    }

    var body: some View {
        Text("\(percent)% conf.")
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.13))
            .clipShape(Capsule())
    }
}

struct EstimateDisclaimerBanner: View {
    var compact: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(NutriTheme.primary)
                .font(.subheadline)
                .padding(.top, 1)
            Text(
                compact
                    ? "AI nutritional values are visual estimates, not laboratory measurements. Review and adjust portions before saving."
                    : "Visual AI estimates cannot measure exact weight, hidden oils, or sauces. Always review and correct items and portions before confirming."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NutriTheme.primarySoft)
        .clipShape(RoundedRectangle(cornerRadius: NutriTheme.cornerRadiusSmall, style: .continuous))
    }
}

// MARK: - Primary & Secondary Button Styles

struct NutriPrimaryButtonStyle: ButtonStyle {
    var tint: Color = NutriTheme.primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(tint.opacity(configuration.isPressed ? 0.85 : 1.0))
            .clipShape(RoundedRectangle(cornerRadius: NutriTheme.cornerRadiusMedium, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct NutriSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(NutriTheme.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(NutriTheme.primarySoft.opacity(configuration.isPressed ? 0.7 : 1.0))
            .clipShape(RoundedRectangle(cornerRadius: NutriTheme.cornerRadiusMedium, style: .continuous))
    }
}

// MARK: - Macro Summary Pill

struct MacroMiniStat: View {
    let label: String
    let value: Double
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text("\(label) \(value.cleanString)g")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}

// MARK: - Section Header

struct NutriSectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.primary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(NutriTheme.primary)
            }
        }
    }
}
