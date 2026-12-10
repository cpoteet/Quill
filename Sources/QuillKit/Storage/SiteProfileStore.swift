import Foundation

public struct SiteProfile: Codable, Equatable, Sendable {
    public var name: String?
    public var iconURL: URL?
    public var iconData: Data?
    /// The site's timezone as WordPress reports it: an identifier (`timezone_string`) or, when the
    /// site is set to a plain UTC offset, that offset (`gmt_offset`). Absent in profiles stored before 2026-12-09.
    public var timeZoneID: String?
    public var gmtOffsetSeconds: Int?

    public init(name: String? = nil, iconURL: URL? = nil, iconData: Data? = nil,
                timeZoneID: String? = nil, gmtOffsetSeconds: Int? = nil) {
        self.name = name
        self.iconURL = iconURL
        self.iconData = iconData
        self.timeZoneID = timeZoneID
        self.gmtOffsetSeconds = gmtOffsetSeconds
    }

    /// The zone Gutenberg shows dates in; nil when the site never said.
    public var timeZone: TimeZone? {
        if let id = timeZoneID, !id.isEmpty, let zone = TimeZone(identifier: id) { return zone }
        return gmtOffsetSeconds.flatMap(TimeZone.init(secondsFromGMT:))
    }
}

/// Site names and icons keyed by `siteKey`, kept out of `Credentials` because credential equality triggers a reload.
public struct SiteProfileStore: Sendable {
    private let store: JSONFileStore<[String: SiteProfile]>

    public init(in baseDirectory: URL? = nil) {
        store = JSONFileStore("site_profiles.json", in: baseDirectory)
    }

    public func profile(for siteKey: String) -> SiteProfile? {
        (try? store.load())??[siteKey]
    }

    public func setProfile(_ profile: SiteProfile?, for siteKey: String) throws {
        var profiles = (try? store.load()) ?? [:]
        profiles[siteKey] = profile
        try store.save(profiles)
    }
}
