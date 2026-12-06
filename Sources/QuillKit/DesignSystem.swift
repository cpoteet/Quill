import SwiftUI

extension Color {
    private static func srgb(_ hex: UInt32) -> Color {
        Color(.sRGB,
              red:   Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue:  Double(hex & 0xFF) / 255)
    }

    /// The editor's document surface. `editor.html` mirrors this colour's two resolved values; they must move together.
    static let wpContentSurface = Color(nsColor: .textBackgroundColor)

    /// The empty-state quill, sitting just above the background in either theme.
    static let quillMark = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x5A / 255, green: 0x53 / 255, blue: 0x48 / 255, alpha: 1)
            : NSColor(srgbRed: 0xD8 / 255, green: 0xCD / 255, blue: 0xBD / 255, alpha: 1)
    })

    /// The three strengths of amber wash. `editor.html` has the same three as `--amber-wash-*`;
    /// both sit on the accent fill (#C77700 light, #BF801E dark), and they must move together.
    enum AmberWash {
        /// A hint: the ⌘ section a drag would carry, an onboarding info callout.
        case faint
        /// A selected row (`ListSelectionBackground`), a selected table cell.
        case selection
        /// The table-size picker's chosen cells.
        case strong

        nonisolated var opacity: (light: Double, dark: Double) {
            switch self {
            case .faint:     return (0.08, 0.11)
            case .selection: return (0.20, 0.28)
            case .strong:    return (0.30, 0.42)
            }
        }
    }

    static func amberWash(_ level: AmberWash) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let accent = NSColor.controlAccentColor
            return accent.withAlphaComponent(dark ? level.opacity.dark : level.opacity.light)
        })
    }

    /// An amber line or outline: a selected item's stroke, a drop target, the Outline's
    /// current-block bar. The accent in light; in dark the brighter amber `editor.html` draws its
    /// outlines in (`--accent`), because a thin #BF801E line is hard to see on a dark surface.
    static let accentLine = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0xF0 / 255, green: 0xB4 / 255, blue: 0x50 / 255, alpha: 1)
            : NSColor.controlAccentColor
    })

    /// Maps a PostItem.statusBadge string to a display color.
    /// Local posts and pages share one colour; `PostListRow` already names the type in its subtitle.
    static func statusColor(_ badge: String) -> Color {
        switch badge {
        case "publish":                  return srgb(0x3E9E63)
        case "draft":                    return srgb(0xD99A2B)
        case "future":                   return srgb(0x4A8CCE)
        case "pending":                  return srgb(0xCF6B46)
        case "private":                  return srgb(0x3E9FA8)
        case "local-post", "local-page": return srgb(0x6C63C9)
        default:                         return Color(.tertiaryLabelColor)
        }
    }
}

/// Shape carries the status alongside `Color.statusColor(_:)`, so colour is never the sole signal.
func statusSymbol(_ badge: String) -> String {
    switch badge {
    case "publish":    return "checkmark.circle.fill"
    case "draft":      return "pencil.circle.fill"
    case "future":     return "clock.circle.fill"
    case "pending":    return "ellipsis.circle.fill"
    case "private":    return "lock.circle.fill"
    case "local-post", "local-page": return "tray.circle.fill"
    default:           return "circle.fill"
    }
}

// MARK: - Section label

/// The heading above an inspector or sheet section. One spelling for the whole app.
struct SectionLabel: View {
    private let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}

// MARK: - Errors

/// An error shown beside the thing that failed, inside a form, sheet or panel.
struct InlineError: View {
    let message: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(.red)
                .accessibilityHidden(true)
            Text(message)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A failure that leaves a whole pane with nothing to show.
struct PaneError: View {
    let title: String
    let message: String
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(title)
            } icon: {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.red)
            }
        } description: {
            Text(message)
        } actions: {
            Button("Retry", action: retry)
        }
    }
}

// MARK: - Toast

enum ToastStyle {
    case success, info, error

    var duration: Duration { self == .error ? .seconds(6) : .seconds(2) }
}

struct ToastView: View {
    let message: String
    var style: ToastStyle = .success

    private var systemImage: String {
        switch style {
        case .success: "checkmark.circle.fill"
        case .info: "info.circle.fill"
        case .error: "xmark.circle.fill"
        }
    }

    private var iconColor: Color {
        switch style {
        case .success: .green
        case .info: .blue
        case .error: .red
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .foregroundStyle(iconColor)
                .font(.system(size: 13, weight: .medium))
                .accessibilityHidden(true)
            Text(message)
                .font(.body)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.10), radius: 6, x: 0, y: 2)
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 0)
    }
}

/// Shown while a dropped image is converted and uploaded, before it is inserted.
/// Matches `ToastView`'s surface so the two read as one family.
struct UploadStatusPill: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text(message)
                .font(.body)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.10), radius: 6, x: 0, y: 2)
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 0)
    }
}

extension View {
    /// Bottom-center progress pill. Uses the same slot as `toast(message:style:token:)`;
    /// callers clear whichever is showing before presenting the other, so the two never overlap.
    func uploadStatus(_ message: Binding<String?>) -> some View {
        ZStack(alignment: .bottom) {
            self
            if let msg = message.wrappedValue {
                UploadStatusPill(message: msg)
                    .padding(.bottom, 20)
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .opacity.combined(with: .scale(scale: 0.92))
                        )
                    )
                    .zIndex(1)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: message.wrappedValue != nil)
    }
}

extension View {
    /// `token` should be bumped by the caller on every toast presentation (even when the
    /// message text is unchanged from the previous toast) — keying the dismiss timer on the
    /// message string alone can't distinguish "still showing the first toast" from "a second,
    /// textually-identical toast just replaced it", so an unchanged string would inherit
    /// whatever time was left on the first toast's timer instead of a fresh `ToastStyle.duration`.
    func toast(message: Binding<String?>, style: Binding<ToastStyle> = .constant(.success), token: Int = 0, bottomPadding: CGFloat = 20) -> some View {
        ZStack(alignment: .bottom) {
            self
            if let msg = message.wrappedValue {
                ToastView(message: msg, style: style.wrappedValue)
                    .padding(.bottom, bottomPadding)
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .opacity.combined(with: .scale(scale: 0.92))
                        )
                    )
                    .zIndex(1)
                    .task(id: token) {
                        AccessibilityNotification.Announcement(msg).post()
                        try? await Task.sleep(for: style.wrappedValue.duration)
                        guard !Task.isCancelled else { return }
                        message.wrappedValue = nil
                        style.wrappedValue = .success
                    }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: message.wrappedValue != nil)
    }
}
