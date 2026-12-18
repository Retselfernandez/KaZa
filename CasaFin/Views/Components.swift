import SwiftUI

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.line, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func appCard(padding: CGFloat = 16) -> some View {
        modifier(CardModifier(padding: padding))
    }
}

struct KaZaBrandHeader: View {
    var height: CGFloat = 58
    var alignment: Alignment = .leading

    var body: some View {
        Image("KaZaBrand")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .frame(maxWidth: .infinity, alignment: alignment)
            .accessibilityLabel("KaZa — Tu hogar financiero global")
    }
}

struct ImportLoadingOverlay: View {
    var body: some View {
        VStack(spacing: 10) {
            ProgressView()
                .controlSize(.large)
                .tint(Color.accentGreen)
            Text("Procesando extracto…")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
            Text("PDF, Excel o CSV")
                .font(.caption2)
                .foregroundStyle(Color.muted)
        }
        .padding(22)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.line, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.12), radius: 16, y: 6)
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Color.muted)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.ink)
            }
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    var subtitle: String = ""
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(tint)
                    .frame(width: 24, height: 24)
                    .background(tint.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .tracking(0.5)
                    .foregroundStyle(Color.muted)
                    .lineLimit(1)
            }
            Text(value)
                .font(.headline.weight(.bold))
                .foregroundStyle(Color.ink)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .monospacedDigit()
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(Color.muted)
                    .lineLimit(2)
            }
        }
        .appCard(padding: 13)
    }
}

struct SplitBar: View {
    let leadingShare: Double
    let leadingColor: Color
    let trailingColor: Color

    var body: some View {
        GeometryReader { proxy in
            let clamped = min(max(leadingShare, 0), 1)
            HStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(leadingColor)
                    .frame(width: max(proxy.size.width * clamped - 1, 0))
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(trailingColor)
            }
        }
        .frame(height: 8)
        .accessibilityLabel("Reparto \(leadingShare.percent()) / \((1 - leadingShare).percent())")
    }
}

struct Badge: View {
    let text: String
    let color: Color
    var filled: Bool = false

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(filled ? Color.white : color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(filled ? color : color.opacity(0.13))
            .clipShape(Capsule())
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(isSelected ? Color.accentGreen : Color.appCard)
                .foregroundStyle(isSelected ? Color.white : Color.ink)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(isSelected ? Color.clear : Color.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Color.accentGreen)
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.ink)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .appCard()
    }
}

struct CategoryIcon: View {
    let category: String
    var tint: Color = Color.accentBlue
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: CategoryCatalog.icon(for: category))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct FormFieldLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .tracking(0.6)
            .foregroundStyle(Color.muted)
    }
}
