import SwiftUI

public struct PostListRow: View {
    let item: PostItem
    /// The site's zone, so a post's date reads as it does in wp-admin (2026-12-09 #16 follow-up).
    let timeZone: TimeZone

    public init(item: PostItem, timeZone: TimeZone = .current) {
        self.item = item
        self.timeZone = timeZone
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(item.title)
                .font(.body.weight(.medium))
                .lineLimit(2)
            HStack(spacing: 5) {
                statusDot
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private var statusDot: some View {
        Circle()
            .fill(statusColor)
            .frame(width: 6, height: 6)
            .accessibilityHidden(true)
    }

    private var statusColor: Color { Color.statusColor(item.statusBadge) }

    private var subtitle: String {
        guard case .remote(let post) = item else { return Self.subtitle(for: item, dateText: "") }
        return Self.subtitle(for: item, dateText: Self.dateText(for: post, timeZone: timeZone))
    }

    nonisolated static func statusLabel(_ status: String) -> String {
        switch status {
        case "publish": return "Published"
        case "draft":   return "Draft"
        case "future":  return "Scheduled"
        case "pending": return "Pending"
        case "private": return "Private"
        default:        return status.capitalized
        }
    }

    nonisolated static func subtitle(for item: PostItem, dateText: String) -> String {
        switch item {
        case .remote(let post):
            if post.type == "page" { return statusLabel(post.status) }
            return dateText + " \u{00B7} " + statusLabel(post.status)
        case .local(let draft):
            return "\(draft.type.capitalized) Draft"
        }
    }

    nonisolated static func dateText(for post: WPPost, timeZone: TimeZone = .current) -> String {
        guard !post.dateGmt.isEmpty, let date = PostSettings.parseWPDate(post.dateGmt) else { return formattedDate(post.date, timeZone: timeZone) }
        return date.formatted(dayStyle(timeZone))
    }

    nonisolated private static func dayStyle(_ timeZone: TimeZone) -> Date.FormatStyle {
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted)
        style.timeZone = timeZone
        return style
    }

    nonisolated private static let dateFormatters: [DateFormatter] = {
        ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ssZ", "yyyy-MM-dd'T'HH:mm:ssZZZZZ"].map { fmt in
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.dateFormat = fmt
            return df
        }
    }()

    // A `date` with no offset is the site's own wall time, so it is read in the zone it is shown in.
    nonisolated static func formattedDate(_ iso: String, timeZone: TimeZone = .current) -> String {
        for template in dateFormatters {
            let df = DateFormatter()
            df.locale = template.locale
            df.dateFormat = template.dateFormat
            df.timeZone = timeZone
            if let date = df.date(from: iso) {
                return date.formatted(dayStyle(timeZone))
            }
        }
        return String(iso.prefix(10))
    }
}
