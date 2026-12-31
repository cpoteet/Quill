import Foundation

public struct CurrentUserInfo: Sendable, Equatable {
    public let id: Int
    public let canPostUnfilteredHTML: Bool?
}

public struct WordPressClient: Sendable {
    private let credentials: Credentials
    private let session: URLSession

    // Shared ephemeral session — reuses the connection pool across all client instances.
    // Ephemeral config keeps URLSession away from the system keychain credential store.
    private static let sharedSession: URLSession = URLSession(configuration: .ephemeral)

    public init(credentials: Credentials, session: URLSession? = nil) {
        self.credentials = credentials
        self.session = session ?? Self.sharedSession
    }

    // MARK: - Posts

    public func fetchPosts(page: Int = 1, perPage: Int = 100) async throws -> [WPPost] {
        let url = try endpoint(
            "posts",
            query: [
                "per_page": "\(perPage)", "page": "\(page)", "context": "edit",
                "status": "publish,draft,private,future,pending",
            ])
        return try await get(url)
    }

    /// Fetches every post across all pages. `expectedPages` is how many the last load had.
    public func fetchAllPosts(perPage: Int = 100, expectedPages: Int = 1) async throws -> [WPPost] {
        try await fetchPostList(resource: "posts", perPage: perPage, expectedPages: expectedPages)
    }

    /// Fetches every page across all pages. `expectedPages` is how many the last load had.
    public func fetchAllPages(perPage: Int = 100, expectedPages: Int = 1) async throws -> [WPPost] {
        try await fetchPostList(resource: "pages", perPage: perPage, expectedPages: expectedPages)
    }

    private func fetchPostList(resource: String, perPage: Int, expectedPages: Int) async throws -> [WPPost] {
        let fields = "id,type,title,status,date,date_gmt,modified,modified_gmt,author,slug,link,featured_media,categories,tags,parent,comment_status"
        return try await fetchAllPaginated(
            resource: resource,
            query: [
                "per_page": "\(perPage)", "context": "edit",
                "status": "publish,draft,private,future,pending",
                "_fields": fields,
            ],
            expectedPages: expectedPages)
    }

    private static let maxConcurrentPages = 4

    /// Page 1 says how many pages there are; `expectedPages` go out beside it, and one past the end is dropped.
    private func fetchAllPaginated<T: Decodable & Sendable>(
        resource: String, query: [String: String], expectedPages: Int = 1
    ) async throws -> [T] {
        typealias Page = (items: [T], total: Int?)
        var pages: [Int: Result<Page, Error>] = [:]
        var lastPage = max(expectedPages, 1)
        try await withThrowingTaskGroup(of: (Int, Result<Page, Error>).self) { group in
            var next = 1
            var running = 0
            func startMore() {
                while next <= lastPage, running < Self.maxConcurrentPages {
                    let page = next
                    group.addTask {
                        do { return (page, .success(try await fetchListPage(resource: resource, query: query, page: page))) }
                        catch { return (page, .failure(error)) }
                    }
                    next += 1
                    running += 1
                }
            }
            startMore()
            while let (page, result) = try await group.next() {
                running -= 1
                pages[page] = result
                if page == 1 { lastPage = max(try result.get().total ?? 1, 1) }
                // Any page the list needs fails it at once; before page 1 answers, a failed one may be past the end.
                if pages[1] != nil { for (number, answer) in pages where number <= lastPage { _ = try answer.get() } }
                startMore()
            }
        }
        return try (1...lastPage).flatMap { try pages[$0]?.get().items ?? [] }
    }

    private func fetchListPage<T: Decodable>(resource: String, query: [String: String], page: Int) async throws -> (items: [T], total: Int?) {
        let url = try endpoint(resource, query: query.merging(["page": "\(page)"]) { $1 })
        let (data, http) = try await send(authorizedRequest(url: url, method: "GET"))
        do {
            return (try JSONDecoder().decode([T].self, from: data),
                    http?.value(forHTTPHeaderField: "X-WP-TotalPages").flatMap(Int.init))
        } catch {
            throw APIError.decodingError(error)
        }
    }

    /// The server version alone, for the conflict check: WordPress skips rendering the post for it.
    public func fetchModified(id: Int, type: String) async throws -> String {
        struct Version: Decodable { let modified: String }
        let version: Version = try await get(endpoint("\(type == "page" ? "pages" : "posts")/\(id)",
                                                      query: ["context": "edit", "_fields": "modified"]))
        return version.modified
    }

    public func fetchPost(id: Int) async throws -> WPPost {
        let url = try endpoint("posts/\(id)", query: ["context": "edit"])
        return try await get(url)
    }

    public func fetchPage(id: Int) async throws -> WPPost {
        let url = try endpoint("pages/\(id)", query: ["context": "edit"])
        return try await get(url)
    }

    /// Published patterns only, one request per 100. View context, because edit context drops patterns the user can't edit.
    public func fetchSyncedPatterns(ids: [Int]) async throws -> [WPSyncedPattern] {
        var patterns: [WPSyncedPattern] = []
        for start in stride(from: 0, to: ids.count, by: 100) {
            let batch = ids[start..<min(start + 100, ids.count)]
            let query = [
                "include": batch.map(String.init).joined(separator: ","),
                "per_page": "\(batch.count)",
                "status": "publish",
                "_fields": "id,title,content.protected",
            ]
            let page: [WPSyncedPattern] = try await get(try endpoint("blocks", query: query))
            patterns.append(contentsOf: page)
        }
        return patterns
    }

    /// Opens the pattern in the block editor, on block and classic themes alike.
    public func syncedPatternEditURL(id: Int) -> URL? {
        var base = credentials.siteURL.absoluteString
        if base.hasSuffix("/") { base = String(base.dropLast()) }
        return URL(string: "\(base)/wp-admin/post.php?post=\(id)&action=edit")
    }

    public func createPost(_ payload: PostPayload) async throws -> WPPost {
        let url = try endpoint("posts")
        return try await post(url, body: payload)
    }

    public func updatePost(id: Int, payload: PostPayload) async throws -> WPPost {
        let url = try endpoint("posts/\(id)")
        return try await put(url, body: payload)
    }

    public func createPage(_ payload: PostPayload) async throws -> WPPost {
        let url = try endpoint("pages")
        return try await post(url, body: payload)
    }

    public func updatePage(id: Int, payload: PostPayload) async throws -> WPPost {
        let url = try endpoint("pages/\(id)")
        return try await put(url, body: payload)
    }

    /// Writes only the footnote bodies; `type` is the post's REST type, "post" or "page".
    public func updateFootnotes(postID: Int, type: String, footnotes: String) async throws {
        let url = try endpoint("\(type == "page" ? "pages" : "posts")/\(postID)")
        let _: WPPost = try await put(url, body: FootnotesPayload(meta: .init(footnotes: footnotes)))
    }

    public func trashPost(id: Int) async throws {
        try await trash(endpoint("posts/\(id)", query: ["force": "false"]))
    }

    public func trashPage(id: Int) async throws {
        try await trash(endpoint("pages/\(id)", query: ["force": "false"]))
    }

    // WordPress answers 410 (rest_already_trashed) for a post already in the Trash, which is where
    // the delete was sending it: trashed elsewhere, the post stayed listed here, and deleting it
    // reported "The request didn't go through (HTTP 410)" and left the row in place.
    private func trash(_ url: URL) async throws {
        do {
            try await performVoid(authorizedRequest(url: url, method: "DELETE"))
        } catch APIError.httpError(statusCode: 410, _) {
            return
        }
    }

    // MARK: - Media

    /// `offset` overrides `page` server-side, for paging a window the client itself mutates.
    public func fetchMedia(
        page: Int = 1,
        perPage: Int = 50,
        mediaType: String? = nil,
        search: String? = nil,
        offset: Int? = nil
    ) async throws -> [WPMedia] {
        var query = ["per_page": "\(perPage)", "page": "\(page)", "context": "edit"]
        if let mediaType, !mediaType.isEmpty { query["media_type"] = mediaType }
        if let search, !search.isEmpty { query["search"] = search }
        if let offset { query["offset"] = "\(offset)" }
        let url = try endpoint("media", query: query)
        return try await get(url)
    }

    /// One request per 100 items, WordPress's `per_page` cap; an empty `include` would return the whole library.
    public func fetchMedia(ids: [Int]) async throws -> [WPMedia] {
        var media: [WPMedia] = []
        for start in stride(from: 0, to: ids.count, by: 100) {
            let batch = ids[start..<min(start + 100, ids.count)]
            let query = [
                "include": batch.map(String.init).joined(separator: ","),
                "per_page": "\(batch.count)",
                "context": "edit",
            ]
            let page: [WPMedia] = try await get(try endpoint("media", query: query))
            media.append(contentsOf: page)
        }
        return media
    }

    /// Whether WordPress's search still returns the item, which a Title or Caption change can alter.
    public func mediaMatchesSearch(id: Int, search: String) async throws -> Bool {
        let query = ["include": "\(id)", "search": search, "per_page": "1", "context": "edit"]
        let media: [WPMedia] = try await get(try endpoint("media", query: query))
        return media.contains { $0.id == id }
    }

    public func fetchMediaItem(id: Int) async throws -> WPMedia {
        let url = try endpoint("media/\(id)", query: ["context": "edit"])
        return try await get(url)
    }

    public func uploadMedia(fileURL: URL, filename: String, mimeType: String) async throws -> WPMedia {
        let url = try endpoint("media")
        var request = authorizedRequest(url: url, method: "POST")
        request.setValue(mimeType, forHTTPHeaderField: "Content-Type")
        let safe = WordPressClient.sanitizeFilename(filename)
        let encoded = safe.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? safe
        request.setValue(
            "attachment; filename=\"\(safe)\"; filename*=UTF-8''\(encoded)",
            forHTTPHeaderField: "Content-Disposition"
        )
        let (data, _) = try await sendUpload(request, fromFile: fileURL)
        do {
            return try JSONDecoder().decode(WPMedia.self, from: data)
        } catch {
            throw APIError.decodingError(error)
        }
    }

    static func sanitizeFilename(_ filename: String) -> String {
        let ext = (filename as NSString).pathExtension
        let stem = (filename as NSString).deletingPathExtension
        var sanitized = String(stem.unicodeScalars.map { scalar in
            if scalar.value < 32 || scalar.value == 127 { return Character("-") }
            if scalar.properties.generalCategory == .spaceSeparator { return Character(" ") }
            if scalar == "\"" || scalar == "\\" { return Character("-") }
            return Character(scalar)
        })
        sanitized = sanitized.trimmingCharacters(in: .whitespaces)
        if sanitized.isEmpty { sanitized = "upload" }
        return ext.isEmpty ? sanitized : "\(sanitized).\(ext)"
    }

    public func deleteMedia(id: Int) async throws {
        let url = try endpoint("media/\(id)", query: ["force": "true"])
        let request = authorizedRequest(url: url, method: "DELETE")
        try await performVoid(request)
    }

    public func updateMediaAltText(id: Int, altText: String) async throws -> WPMedia {
        // WordPress accepts POST for partial media updates (only alt_text changes)
        let url = try endpoint("media/\(id)")
        return try await post(url, body: MediaAltPayload(altText: altText))
    }

    public func updateMediaTitle(id: Int, title: String) async throws -> WPMedia {
        let url = try endpoint("media/\(id)")
        return try await post(url, body: MediaTitlePayload(title: title))
    }

    public func updateMediaCaption(id: Int, caption: String) async throws -> WPMedia {
        let url = try endpoint("media/\(id)")
        return try await post(url, body: MediaCaptionPayload(caption: caption))
    }

    // MARK: - Current user

    /// Without `unfiltered_html`, WordPress strips `<script>` and `<style>` on save; see API/CLAUDE.md for why a post's action link decides.
    public func currentUser() async throws -> CurrentUserInfo {
        let user: CurrentUser = try await get(endpoint("users/me", query: ["context": "edit"]))
        guard user.capabilities.unfilteredHTML else { return CurrentUserInfo(id: user.id, canPostUnfilteredHTML: false) }
        guard let posts: [PostActions] = try? await get(endpoint("posts", query: [
            "context": "edit", "status": "any", "per_page": "1", "_fields": "id,_links",
        ])) else { return CurrentUserInfo(id: user.id, canPostUnfilteredHTML: nil) }
        guard let post = posts.first else { return CurrentUserInfo(id: user.id, canPostUnfilteredHTML: true) }
        let allowed = post.links.keys.contains { ["wp:action-unfiltered-html", "https://api.w.org/action-unfiltered-html"].contains($0) }
        return CurrentUserInfo(id: user.id, canPostUnfilteredHTML: allowed)
    }

    private struct PostActions: Decodable {
        struct Ignored: Decodable { init(from decoder: Decoder) {} }
        let links: [String: Ignored]
        enum CodingKeys: String, CodingKey { case links = "_links" }
    }

    // Reads one key: plugins add capabilities whose values are not booleans (siolon.com's `can_runPHP` is a string).
    private struct CurrentUser: Decodable {
        struct Capabilities: Decodable {
            let unfilteredHTML: Bool
            enum CodingKeys: String, CodingKey { case unfilteredHTML = "unfiltered_html" }
            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                unfilteredHTML = (try? container.decode(Bool.self, forKey: .unfilteredHTML)) ?? false
            }
        }
        let id: Int
        let capabilities: Capabilities
    }

    // MARK: - Site

    public func fetchSiteProfile() async throws -> SiteProfile {
        let index: SiteIndex = try await get(restURL("", query: ["_fields": "name,site_icon_url,timezone_string,gmt_offset"]))
        return SiteProfile(name: index.name.flatMap { $0.isEmpty ? nil : $0.decodingHTMLEntities() },
                           iconURL: index.siteIconURL.flatMap { $0.isEmpty ? nil : URL(string: $0) },
                           timeZoneID: index.timezoneString.flatMap { $0.isEmpty ? nil : $0 },
                           gmtOffsetSeconds: index.gmtOffsetSeconds)
    }

    struct SiteIndex: Decodable {
        let name: String?
        let siteIconURL: String?
        let timezoneString: String?
        /// WordPress sends `gmt_offset` as a number or a string ("5.5"), in hours.
        let gmtOffsetSeconds: Int?
        enum CodingKeys: String, CodingKey {
            case name
            case timezoneString = "timezone_string"
            case gmtOffset = "gmt_offset"
            case siteIconURL = "site_icon_url"
        }
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decodeIfPresent(String.self, forKey: .name)
            siteIconURL = try c.decodeIfPresent(String.self, forKey: .siteIconURL)
            timezoneString = try c.decodeIfPresent(String.self, forKey: .timezoneString)
            let hours = (try? c.decodeIfPresent(Double.self, forKey: .gmtOffset))
                ?? (try? c.decodeIfPresent(String.self, forKey: .gmtOffset)).flatMap { $0.flatMap(Double.init) }
            gmtOffsetSeconds = hours.map { Int(($0 * 3600).rounded()) }
        }
    }

    // MARK: - Taxonomies

    public func fetchAllCategories() async throws -> [WPCategory] {
        try await fetchAllPaginated(resource: "categories", query: ["per_page": "100", "_fields": "id,name,slug,count,parent"])
    }

    public func fetchAllTags() async throws -> [WPTag] {
        try await fetchAllPaginated(resource: "tags", query: ["per_page": "100", "_fields": "id,name,slug,count"])
    }

    public func createTag(name: String) async throws -> WPTag {
        try await createTerm(name: name, in: "tags")
    }

    public func createCategory(name: String) async throws -> WPCategory {
        try await createTerm(name: name, in: "categories")
    }

    // A term created elsewhere since the lists were cached comes back as term_exists; use that term, as Gutenberg does.
    private func createTerm<T: Decodable>(name: String, in taxonomy: String) async throws -> T {
        do {
            return try await post(try endpoint(taxonomy), body: TaxonomyPayload(name: name))
        } catch let error as APIError {
            guard let id = error.existingTermID else { throw error }
            return try await get(try endpoint("\(taxonomy)/\(id)"))
        }
    }

    // MARK: - Autosave (for Preview)

    public func createAutosave(postID: Int, payload: PostPayload) async throws {
        try await postAutosave(try endpoint("posts/\(postID)/autosaves"), payload: payload)
    }

    public func createPageAutosave(postID: Int, payload: PostPayload) async throws {
        try await postAutosave(try endpoint("pages/\(postID)/autosaves"), payload: payload)
    }

    private func postAutosave(_ url: URL, payload: PostPayload) async throws {
        var request = authorizedRequest(url: url, method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)
        try await performVoid(request)
    }

    // MARK: - Search

    private struct WPSearchItem: Decodable {
        let id: Int
        let title: String   // plain string in /wp/v2/search (not a rendered object)
        let url: String
        let type: String    // "post", or a term's taxonomy: "category", "post_tag"
        let subtype: String? // "post" or "page"; terms have none
    }

    public func searchLinks(query: String) async throws -> [LinkSearchResult] {
        let postsURL = try endpoint("search", query: [
            "search": query, "type": "post", "subtype": "post,page", "per_page": "5",
        ])
        let termsURL = try endpoint("search", query: [
            "search": query, "type": "term", "subtype": "category,post_tag", "per_page": "5",
        ])
        let mediaURL = try endpoint("media", query: [
            "search": query, "per_page": "3",
        ])

        async let postFetch: [WPSearchItem] = get(postsURL)
        async let termFetch: [WPSearchItem] = get(termsURL)
        async let mediaFetch: [WPMedia] = get(mediaURL)

        var failures: [Error] = []
        var posts: [WPSearchItem] = [], terms: [WPSearchItem] = [], medias: [WPMedia] = []
        do { posts = try await postFetch } catch { failures.append(error) }
        do { terms = try await termFetch } catch { failures.append(error) }
        do { medias = try await mediaFetch } catch { failures.append(error) }
        // Partial results beat an error; a search where every request failed is reported.
        if failures.count == 3, let first = failures.first { throw first }

        var results: [LinkSearchResult] = []

        for item in posts {
            let type: LinkResultType = item.subtype == "page" ? .page : .post
            results.append(LinkSearchResult(
                id: "\(type.rawValue)-\(item.id)",
                title: item.title, url: item.url, type: type
            ))
        }
        for item in terms {
            let type: LinkResultType = item.type == "post_tag" ? .tag : .category
            results.append(LinkSearchResult(
                id: "\(type.rawValue)-\(item.id)",
                title: item.title, url: item.url, type: type
            ))
        }
        for item in medias {
            results.append(LinkSearchResult(
                id: "media-\(item.id)",
                title: item.title.rendered, url: item.sourceURL, type: .media
            ))
        }

        return results
    }

    // MARK: - Helpers

    private func endpoint(_ path: String, query: [String: String] = [:]) throws -> URL {
        try restURL("wp/v2/\(path)", query: query)
    }

    private func restURL(_ route: String, query: [String: String] = [:]) throws -> URL {
        var base = credentials.siteURL.absoluteString
        if base.hasSuffix("/") { base = String(base.dropLast()) }
        guard var components = URLComponents(string: "\(base)/wp-json/\(route)")
        else { throw APIError.invalidURL }
        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
            // URLComponents leaves a literal "+" unescaped (it's a valid query char per RFC 3986),
            // but WordPress/PHP decodes "+" as a space — escape it so values round-trip literally.
            components.percentEncodedQuery = components.percentEncodedQuery?
                .replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = components.url else { throw APIError.invalidURL }
        return url
    }

    private func authorizedRequest(url: URL, method: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(credentials.basicAuthHeader, forHTTPHeaderField: "Authorization")
        // WordPress turns off display_errors only for requests it recognises as JSON.
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        let request = authorizedRequest(url: url, method: "GET")
        return try await perform(request)
    }

    private func post<T: Decodable, B: Encodable>(_ url: URL, body: B) async throws -> T {
        var request = authorizedRequest(url: url, method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return try await perform(request)
    }

    private func put<T: Decodable, B: Encodable>(_ url: URL, body: B) async throws -> T {
        var request = authorizedRequest(url: url, method: "PUT")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return try await perform(request)
    }

    private struct FootnotesPayload: Encodable {
        struct Meta: Encodable { let footnotes: String }
        let meta: Meta
    }

    private struct TaxonomyPayload: Encodable {
        let name: String
    }

    private struct MediaAltPayload: Encodable {
        let altText: String
        enum CodingKeys: String, CodingKey { case altText = "alt_text" }
    }

    private struct MediaTitlePayload: Encodable {
        let title: String
    }

    private struct MediaCaptionPayload: Encodable {
        let caption: String
    }

    /// Sends a request, mapping cancellation and HTTP errors. Returns the body data and
    /// the HTTP response (so callers can read pagination headers like `X-WP-TotalPages`).
    private func send(_ request: URLRequest) async throws -> (data: Data, http: HTTPURLResponse?) {
        try await handleTransportResponse { try await session.data(for: request) }
    }

    private func sendUpload(_ request: URLRequest, fromFile fileURL: URL) async throws -> (data: Data, http: HTTPURLResponse?) {
        try await handleTransportResponse { try await session.upload(for: request, fromFile: fileURL) }
    }

    /// Shared response handling for `send`/`sendUpload` — the two differ only in which
    /// URLSession call performs the transport (plain data task vs. file upload task).
    private func handleTransportResponse(
        _ transport: () async throws -> (Data, URLResponse)
    ) async throws -> (data: Data, http: HTTPURLResponse?) {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await transport()
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw CancellationError()
        } catch {
            throw APIError.networkError(error)
        }
        let http = response as? HTTPURLResponse
        if let http, http.statusCode >= 300 {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw APIError.httpError(statusCode: http.statusCode, body: body)
        }
        let contentType = http?.value(forHTTPHeaderField: "Content-Type") ?? ""
        if contentType.contains("text/html") {
            throw APIError.unexpectedHTML
        }
        return (data, http)
    }

    private func performVoid(_ request: URLRequest) async throws {
        _ = try await send(request)
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, _) = try await send(request)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.decodingError(error)
        }
    }
}
