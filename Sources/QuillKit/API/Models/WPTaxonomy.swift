import Foundation

public struct WPCategory: Identifiable, Codable, Sendable {
    public let id: Int
    public var name: String
    public var slug: String
    public var count: Int
    public var parent: Int
}

public struct WPTag: Identifiable, Codable, Sendable {
    public let id: Int
    public var name: String
    public var slug: String
    public var count: Int
}

public protocol NamedTaxonomy {
    var name: String { get }
}

extension WPCategory: NamedTaxonomy {}
extension WPTag: NamedTaxonomy {}

extension Array where Element: NamedTaxonomy {
    public func sortedByName() -> [Element] {
        sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

// WordPress sends term names entity-encoded ("Food &amp; Drink"). They are decoded once here, so the
// lists, chips, filters and "already exists" matching all use the readable name (2026-12-09 #12).
// `TaxonomyCache` decodes again on load, so a name cached encoded before this fix reads right.
extension WPCategory {
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name).decodingHTMLEntities()
        slug = try c.decode(String.self, forKey: .slug)
        count = try c.decode(Int.self, forKey: .count)
        parent = try c.decode(Int.self, forKey: .parent)
    }
}

extension WPTag {
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name).decodingHTMLEntities()
        slug = try c.decode(String.self, forKey: .slug)
        count = try c.decode(Int.self, forKey: .count)
    }
}
