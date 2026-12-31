import Foundation
import Testing
@testable import QuillKit

// MARK: - Shared fixtures

private let minimalPostJSON = """
{"id":1,"title":{"rendered":"Hello","raw":"Hello"},\
"content":{"rendered":"<p>World</p>","raw":"<p>World</p>"},\
"excerpt":{"rendered":"","raw":""},\
"status":"publish","date":"2024-01-01T00:00:00",\
"modified":"2024-01-01T00:00:00","slug":"hello","link":"https://example.com/hello",\
"featured_media":0,"categories":[],"tags":[]}
"""

private let minimalMediaJSON = """
{"id":5,"title":{"rendered":"photo.jpg"},\
"source_url":"https://example.com/photo.jpg",\
"media_type":"image","mime_type":"image/jpeg",\
"link":"https://example.com/?attachment_id=5","date":"2024-01-01T00:00:00"}
"""

private let minimalCategoryJSON = """
{"id":1,"name":"Tech","slug":"tech","count":5,"parent":0}
"""

private let minimalTagJSON = """
{"id":1,"name":"swift","slug":"swift","count":3}
"""

private let minimalAutosaveJSON = """
{"parent":1}
"""

private let minimalPayload = PostPayload(title: "T", content: "C", status: "draft")

// MARK: - Suite

@Suite(.serialized) struct WordPressClientTests {
    var client: WordPressClient

    init() {
        MockURLProtocol.requestHandler = nil
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: config)
        let credentials = Credentials(
            siteURL: URL(string: "https://example.com")!,
            username: "user",
            appPassword: "pass"
        )
        client = WordPressClient(credentials: credentials, session: session)
    }

    // MARK: - Existing tests

    @Test func fetchPostsDecodesList() async throws {
        let json = """
        [{"id":1,"title":{"rendered":"Hello","raw":"Hello"},
          "content":{"rendered":"<p>World</p>","raw":"<p>World</p>"},
          "excerpt":{"rendered":"","raw":""},
          "status":"publish","date":"2024-01-01T00:00:00",
          "modified":"2024-01-01T00:00:00","slug":"hello","link":"https://example.com/hello",
          "featured_media":0,"categories":[],"tags":[]}]
        """.data(using: .utf8)!

        MockURLProtocol.requestHandler = { _ in
            let response = HTTPURLResponse(
                url: URL(string: "https://example.com")!,
                statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            return (response, json)
        }

        let posts = try await client.fetchPosts()
        #expect(posts.count == 1)
        #expect(posts[0].id == 1)
        #expect(posts[0].title.rendered == "Hello")
    }

    @Test func fetchPostsThrowsOnHTTPError() async throws {
        MockURLProtocol.requestHandler = { _ in
            let response = HTTPURLResponse(
                url: URL(string: "https://example.com")!,
                statusCode: 401, httpVersion: nil, headerFields: nil
            )!
            return (response, Data())
        }

        await #expect(throws: APIError.self) {
            try await client.fetchPosts()
        }
    }

    @Test func trashPostSendsDeleteRequest() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            let response = HTTPURLResponse(
                url: URL(string: "https://example.com")!,
                statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            return (response, Data())
        }
        try await client.trashPost(id: 42)
        #expect(capturedRequest?.httpMethod == "DELETE")
        #expect(capturedRequest?.url?.path.contains("posts/42") == true)
        #expect(capturedRequest?.url?.query?.contains("force=false") == true)
    }

    @Test func trashPostThrowsOnHTTPError() async throws {
        MockURLProtocol.requestHandler = { _ in
            let response = HTTPURLResponse(
                url: URL(string: "https://example.com")!,
                statusCode: 403, httpVersion: nil, headerFields: nil
            )!
            return (response, Data())
        }
        await #expect(throws: APIError.self) {
            try await client.trashPost(id: 42)
        }
    }

    @Test func trashPostTreatsAlreadyTrashedAsDone() async throws {
        MockURLProtocol.requestHandler = { _ in
            let response = HTTPURLResponse(
                url: URL(string: "https://example.com")!,
                statusCode: 410, httpVersion: nil, headerFields: nil
            )!
            let body = #"{"code":"rest_already_trashed","message":"The post has already been deleted.","data":{"status":410}}"#
            return (response, Data(body.utf8))
        }
        try await client.trashPost(id: 42)
        try await client.trashPage(id: 42)
    }

    @Test func trashPageSendsDeleteRequest() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            let response = HTTPURLResponse(
                url: URL(string: "https://example.com")!,
                statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            return (response, Data())
        }
        try await client.trashPage(id: 7)
        #expect(capturedRequest?.httpMethod == "DELETE")
        #expect(capturedRequest?.url?.path.contains("pages/7") == true)
        #expect(capturedRequest?.url?.query?.contains("force=false") == true)
    }

    @Test func searchLinksReturnsMergedResults() async throws {
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            let path = request.url?.path ?? ""
            let query = request.url?.query ?? ""

            if path.contains("/search") && query.contains("type=post") {
                let json = """
                [{"id":1,"title":"Hello Post","url":"https://example.com/hello","type":"post","subtype":"post"},
                 {"id":2,"title":"About Page","url":"https://example.com/about","type":"post","subtype":"page"}]
                """.data(using: .utf8)!
                return (response, json)
            } else if path.contains("/search") && query.contains("type=term") {
                // As WordPress does: rejects "tag", and puts each term's taxonomy in "type" with no "subtype".
                let subtypes = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
                    .queryItems?.first { $0.name == "subtype" }?.value?.split(separator: ",") ?? []
                guard !subtypes.isEmpty, subtypes.allSatisfy({ ["category", "post_tag"].contains($0) }) else {
                    let invalid = HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!
                    return (invalid, #"{"code":"rest_invalid_param","data":{"status":400}}"#.data(using: .utf8)!)
                }
                let json = """
                [{"id":3,"title":"Tech","url":"https://example.com/category/tech","type":"category"},
                 {"id":4,"title":"swift","url":"https://example.com/tag/swift","type":"post_tag"}]
                """.data(using: .utf8)!
                return (response, json)
            } else if path.contains("/media") {
                let json = """
                [{"id":5,"title":{"rendered":"photo.jpg"},"source_url":"https://example.com/wp-content/uploads/photo.jpg",
                  "media_type":"image","mime_type":"image/jpeg","link":"https://example.com/?attachment_id=5","date":"2024-01-01T00:00:00"}]
                """.data(using: .utf8)!
                return (response, json)
            }
            return (response, "[]".data(using: .utf8)!)
        }

        let results = try await client.searchLinks(query: "hello")
        try #require(results.count == 5)
        #expect(results[0].type == .post)
        #expect(results[0].title == "Hello Post")
        #expect(results[0].id == "post-1")
        #expect(results[1].type == .page)
        #expect(results[2].type == .category)
        #expect(results[3].type == .tag)
        #expect(results[4].type == .media)
        #expect(results[4].url == "https://example.com/wp-content/uploads/photo.jpg")
    }

    @Test func searchLinksIgnoresSubrequestFailures() async throws {
        MockURLProtocol.requestHandler = { request in
            let path = request.url?.path ?? ""
            let query = request.url?.query ?? ""
            if path.contains("/search") && query.contains("type=post") {
                let response = HTTPURLResponse(
                    url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil
                )!
                let json = """
                [{"id":1,"title":"Hello","url":"https://example.com/hello","type":"post","subtype":"post"}]
                """.data(using: .utf8)!
                return (response, json)
            }
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil
            )!
            return (response, Data())
        }

        let results = try await client.searchLinks(query: "hello")
        #expect(results.count == 1)
        #expect(results[0].type == .post)
    }

    @Test func searchQueryPlusCharacterIsPercentEscaped() async throws {
        // URLComponents leaves a literal "+" unescaped in query values (valid per RFC 3986),
        // but WordPress/PHP decodes "+" as a space — it must be escaped to "%2B" so the
        // search term round-trips literally instead of becoming "C  C" server-side.
        var capturedQuery: String?
        MockURLProtocol.requestHandler = { request in
            if capturedQuery == nil { capturedQuery = request.url?.query }
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.searchLinks(query: "C++")
        #expect(capturedQuery?.contains("C%2B%2B") == true)
        #expect(capturedQuery?.contains("+") == false)
    }

    // MARK: - §2.1 URL & request construction

    @Test func fetchPostsIncludesRequiredQueryParams() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.fetchPosts()
        let query = capturedRequest?.url?.query ?? ""
        #expect(query.contains("per_page="))
        #expect(query.contains("page="))
        #expect(query.contains("context=edit"))
        #expect(query.contains("publish"))
        #expect(query.contains("draft"))
    }

    @Test func listRequestAsksForModifiedGmtAndAuthor() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.fetchAllPosts()
        let fields = URLComponents(url: capturedRequest!.url!, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "_fields" }?.value?.split(separator: ",") ?? []
        #expect(fields.contains("modified_gmt"))
        #expect(fields.contains("author"))
    }

    /// Answers a list request as WordPress does: `pages` pages of one post each, and a 400 past the end.
    private func servePages(_ pages: Int, failing: Int? = nil) -> RequestedPages {
        let requested = RequestedPages()
        MockURLProtocol.requestHandler = { request in
            let page = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "page" }?.value.flatMap(Int.init) ?? 1
            requested.append(page)
            let ok = page <= pages && page != failing
            let body = ok ? "[\(minimalPostJSON.replacingOccurrences(of: "\"id\":1,", with: "\"id\":\(page),"))]"
                : #"{"code":"rest_post_invalid_page_number","message":"Past the end."}"#
            return (HTTPURLResponse(url: request.url!, statusCode: ok ? 200 : page > pages ? 400 : 500, httpVersion: nil,
                                    headerFields: ["X-WP-TotalPages": "\(pages)"])!, Data(body.utf8))
        }
        return requested
    }

    private final class RequestedPages: @unchecked Sendable {
        private let lock = NSLock()
        private var pages: [Int] = []
        var sorted: [Int] { lock.withLock { pages.sorted() } }
        func append(_ page: Int) { lock.withLock { pages.append(page) } }
    }

    @Test(arguments: [1, 3, 7, 9]) func everyPageArrivesInOrderWhateverWasExpected(expected: Int) async throws {
        let requested = servePages(7)
        #expect(try await client.fetchAllPosts(expectedPages: expected).map(\.id) == Array(1...7))
        #expect(requested.sorted.prefix(7) == [1, 2, 3, 4, 5, 6, 7])
    }

    @Test func aPagePastTheEndOfAShrunkListIsDropped() async throws {
        _ = servePages(1)
        #expect(try await client.fetchAllPosts(expectedPages: 3).map(\.id) == [1])
    }

    @Test func aFailedPageFailsTheWholeList() async throws {
        _ = servePages(3, failing: 2)
        await #expect(throws: APIError.self) { try await client.fetchAllPosts(expectedPages: 3) }
    }

    @Test func aFailedPageStopsTheRestFromBeingRequested() async throws {
        let requested = servePages(60, failing: 2)
        await #expect(throws: APIError.self) { try await client.fetchAllPosts() }
        #expect(requested.sorted.count < 20)
    }

    @Test func termListsAskOnlyForTheFieldsTheyDecode() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data("[]".utf8))
        }
        _ = try await client.fetchAllTags()
        #expect(capturedRequest?.url?.query?.contains("_fields=id,name,slug,count") == true)
        _ = try await client.fetchAllCategories()
        #expect(capturedRequest?.url?.query?.contains("_fields=id,name,slug,count,parent") == true)
    }

    @Test(arguments: [("post", "/posts/9"), ("page", "/pages/9")])
    func theConflictCheckReadsTheVersionAlone(type: String, path: String) async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    Data(#"{"modified":"2026-12-30T10:00:00"}"#.utf8))
        }
        #expect(try await client.fetchModified(id: 9, type: type) == "2026-12-30T10:00:00")
        #expect(capturedRequest?.url?.path.hasSuffix(path) == true)
        #expect(capturedRequest?.url?.query?.contains("_fields=modified") == true)
    }

    @Test func thePageCountIsRememberedPerList() {
        let defaults = UserDefaults(suiteName: "ListPageCountTests")!
        defer { defaults.removePersistentDomain(forName: "ListPageCountTests") }
        #expect(ListPageCount.last(for: "a posts", defaults: defaults) == 1)
        ListPageCount.record(items: 152, for: "a posts", defaults: defaults)
        ListPageCount.record(items: 0, for: "a pages", defaults: defaults)
        #expect(ListPageCount.last(for: "a posts", defaults: defaults) == 2)
        #expect(ListPageCount.last(for: "a pages", defaults: defaults) == 1)
    }

    @Test func createPostUsesPostMethodWithJsonContentType() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalPostJSON.data(using: .utf8)!)
        }
        _ = try await client.createPost(minimalPayload)
        #expect(capturedRequest?.httpMethod == "POST")
        #expect(capturedRequest?.url?.path.hasSuffix("/posts") == true)
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Type") == "application/json")
    }

    @Test func updatePostUsesPutMethodOnPostsId() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalPostJSON.data(using: .utf8)!)
        }
        _ = try await client.updatePost(id: 99, payload: minimalPayload)
        #expect(capturedRequest?.httpMethod == "PUT")
        #expect(capturedRequest?.url?.path.contains("posts/99") == true)
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Type") == "application/json")
    }

    @Test func createPageUsesPostMethodOnPagesEndpoint() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalPostJSON.data(using: .utf8)!)
        }
        _ = try await client.createPage(minimalPayload)
        #expect(capturedRequest?.httpMethod == "POST")
        #expect(capturedRequest?.url?.path.hasSuffix("/pages") == true)
    }

    @Test func updatePageUsesPutMethodOnPagesId() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalPostJSON.data(using: .utf8)!)
        }
        _ = try await client.updatePage(id: 55, payload: minimalPayload)
        #expect(capturedRequest?.httpMethod == "PUT")
        #expect(capturedRequest?.url?.path.contains("pages/55") == true)
    }

    @Test func updateFootnotesSendsOnlyMetaToTheRightEndpoint() async throws {
        var capturedRequest: URLRequest?
        var bodyData = Data()
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            if let stream = request.httpBodyStream {
                stream.open()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable {
                    let n = stream.read(&buffer, maxLength: buffer.count)
                    if n > 0 { bodyData.append(contentsOf: buffer[..<n]) }
                }
                stream.close()
            }
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalPostJSON.data(using: .utf8)!)
        }
        try await client.updateFootnotes(postID: 55, type: "page", footnotes: "[{\"id\":\"a\"}]")
        #expect(capturedRequest?.httpMethod == "PUT")
        #expect(capturedRequest?.url?.path.hasSuffix("pages/55") == true)
        let json = try JSONSerialization.jsonObject(with: bodyData) as? [String: Any]
        #expect(json?.keys.sorted() == ["meta"])
        #expect((json?["meta"] as? [String: String])?["footnotes"] == "[{\"id\":\"a\"}]")
    }

    @Test func authorizationHeaderIncludedInRequests() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.fetchPosts()
        let auth = capturedRequest?.value(forHTTPHeaderField: "Authorization") ?? ""
        #expect(auth.hasPrefix("Basic "))
        #expect(auth.count > "Basic ".count)
    }

    @Test func requestsAcceptJSONSoWordPressHidesPHPWarnings() async throws {
        var capturedRequests: [URLRequest] = []
        MockURLProtocol.requestHandler = { request in
            capturedRequests.append(request)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        _ = try await client.fetchMediaItem(id: 1)
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        try Data([0x89, 0x50]).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }
        _ = try await client.uploadMedia(fileURL: tmp, filename: "photo.png", mimeType: "image/png")
        #expect(capturedRequests.count == 2)
        for request in capturedRequests {
            #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
        }
    }

    @Test func uploadMediaSetsContentTypeFromMimeType() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        try Data([0x89, 0x50]).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }
        _ = try await client.uploadMedia(fileURL: tmp, filename: "photo.png", mimeType: "image/png")
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Type") == "image/png")
    }

    @Test func uploadMediaSetsContentDispositionWithFilename() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        try Data([0xFF, 0xD8]).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }
        _ = try await client.uploadMedia(fileURL: tmp, filename: "photo.jpg", mimeType: "image/jpeg")
        let disposition = capturedRequest?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        #expect(disposition.contains("filename=\"photo.jpg\""))
        #expect(disposition.contains("filename*=UTF-8''"))
    }

    @Test func uploadMediaSpacesInFilenameArePercentEncoded() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        try Data([0xFF, 0xD8]).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }
        _ = try await client.uploadMedia(fileURL: tmp, filename: "my photo.jpg", mimeType: "image/jpeg")
        let disposition = capturedRequest?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        #expect(disposition.contains("filename=\"my photo.jpg\""))
        #expect(disposition.contains("my%20photo.jpg"))
    }

    @Test func deleteMediaSendsDeleteWithForceTrueQuery() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    Data())
        }
        try await client.deleteMedia(id: 77)
        #expect(capturedRequest?.httpMethod == "DELETE")
        #expect(capturedRequest?.url?.path.contains("media/77") == true)
        #expect(capturedRequest?.url?.query?.contains("force=true") == true)
    }

    @Test func fetchMediaItemHitsCorrectEndpointWithEditContext() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        let media = try await client.fetchMediaItem(id: 42)
        #expect(capturedRequest?.url?.path.contains("media/42") == true)
        #expect(capturedRequest?.url?.query?.contains("context=edit") == true)
        #expect(capturedRequest?.httpMethod == "GET")
        #expect(media.id == 5)
    }

    @Test func fetchMediaByIdsSendsIncludeAndPerPage() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    "[\(minimalMediaJSON)]".data(using: .utf8)!)
        }
        let media = try await client.fetchMedia(ids: [3, 1, 2])
        let query = capturedRequest?.url?.query ?? ""
        #expect(capturedRequest?.url?.path.hasSuffix("media") == true)
        #expect(query.contains("include=3,1,2") || query.contains("include=3%2C1%2C2"))
        #expect(query.contains("per_page=3"))
        #expect(query.contains("context=edit"))
        #expect(media.map(\.id) == [5])
    }

    @Test func fetchMediaByIdsSendsNothingForNoIds() async throws {
        var requests = 0
        MockURLProtocol.requestHandler = { request in
            requests += 1
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data("[]".utf8))
        }
        let media = try await client.fetchMedia(ids: [])
        #expect(media.isEmpty)
        #expect(requests == 0)
    }

    @Test func fetchMediaByIdsBatchesPastOneHundred() async throws {
        var queries: [[String: String]] = []
        MockURLProtocol.requestHandler = { request in
            let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            queries.append(Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first }))
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    "[\(minimalMediaJSON)]".data(using: .utf8)!)
        }
        let media = try await client.fetchMedia(ids: Array(1...150))
        #expect(queries.count == 2)
        #expect(queries.map { $0["per_page"] } == ["100", "50"])
        #expect(queries.first?["include"] == (1...100).map(String.init).joined(separator: ","))
        #expect(queries.last?["include"] == (101...150).map(String.init).joined(separator: ","))
        #expect(media.count == 2)
    }

    @Test func mediaMatchesSearchSendsIncludeAndSearch() async throws {
        var query: [String: String] = [:]
        MockURLProtocol.requestHandler = { request in
            let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            query = Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first })
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    "[\(minimalMediaJSON)]".data(using: .utf8)!)
        }
        let matches = try await client.mediaMatchesSearch(id: 5, search: "sun set")
        #expect(query == ["include": "5", "search": "sun set", "per_page": "1", "context": "edit"])
        #expect(matches)
    }

    @Test func mediaMatchesSearchIsFalseForNoResults() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data("[]".utf8))
        }
        #expect(try await client.mediaMatchesSearch(id: 5, search: "sunset") == false)
    }

    @Test func updateMediaAltTextSendsPostToMediaEndpoint() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        _ = try await client.updateMediaAltText(id: 42, altText: "A sunset photo")
        #expect(capturedRequest?.httpMethod == "POST")
        #expect(capturedRequest?.url?.path.contains("media/42") == true)
    }

    @Test func updateMediaAltTextBodyContainsAltText() async throws {
        var bodyData: Data?
        MockURLProtocol.requestHandler = { request in
            var body = Data()
            if let stream = request.httpBodyStream {
                stream.open()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable {
                    let n = stream.read(&buffer, maxLength: buffer.count)
                    if n > 0 { body.append(contentsOf: buffer[..<n]) }
                }
                stream.close()
            }
            bodyData = body
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        _ = try await client.updateMediaAltText(id: 42, altText: "Sunset over a lake")
        let bodyStr = String(data: bodyData ?? Data(), encoding: .utf8) ?? ""
        #expect(bodyStr.contains("alt_text"))
        #expect(bodyStr.contains("Sunset over a lake"))
    }

    @Test func updateMediaAltTextReturnsDecodedMedia() async throws {
        let mediaJSON = """
        {"id":42,"title":{"rendered":"photo.jpg"},\
        "source_url":"https://example.com/photo.jpg",\
        "media_type":"image","mime_type":"image/jpeg",\
        "link":"https://example.com/?attachment_id=42","date":"2024-01-01T00:00:00",\
        "alt_text":"Updated alt text"}
        """
        MockURLProtocol.requestHandler = { request in
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    mediaJSON.data(using: .utf8)!)
        }
        let updated = try await client.updateMediaAltText(id: 42, altText: "Updated alt text")
        #expect(updated.id == 42)
        #expect(updated.altText == "Updated alt text")
    }

    @Test func updateMediaTitleSendsTitleInPostToMediaEndpoint() async throws {
        var capturedRequest: URLRequest?
        var bodyData: Data?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            var body = Data()
            if let stream = request.httpBodyStream {
                stream.open()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable {
                    let n = stream.read(&buffer, maxLength: buffer.count)
                    if n > 0 { body.append(contentsOf: buffer[..<n]) }
                }
                stream.close()
            }
            bodyData = body
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        _ = try await client.updateMediaTitle(id: 42, title: "Lake at dusk")
        #expect(capturedRequest?.httpMethod == "POST")
        #expect(capturedRequest?.url?.path.contains("media/42") == true)
        let body = try JSONSerialization.jsonObject(with: bodyData ?? Data()) as? [String: Any]
        #expect(body?["title"] as? String == "Lake at dusk")
        #expect(body?["alt_text"] == nil)
    }

    @Test func updateMediaCaptionSendsCaptionInPostToMediaEndpoint() async throws {
        var capturedRequest: URLRequest?
        var bodyData: Data?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            var body = Data()
            if let stream = request.httpBodyStream {
                stream.open()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable {
                    let n = stream.read(&buffer, maxLength: buffer.count)
                    if n > 0 { body.append(contentsOf: buffer[..<n]) }
                }
                stream.close()
            }
            bodyData = body
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        let caption = "Photo by <a href=\"https://example.com\">Jane</a>"
        _ = try await client.updateMediaCaption(id: 42, caption: caption)
        #expect(capturedRequest?.httpMethod == "POST")
        #expect(capturedRequest?.url?.path.contains("media/42") == true)
        let body = try JSONSerialization.jsonObject(with: bodyData ?? Data()) as? [String: Any]
        #expect(body?["caption"] as? String == caption)
        #expect(body?.count == 1)
    }

    @Test func updateMediaTitleReturnsDecodedMedia() async throws {
        let mediaJSON = """
        {"id":42,"title":{"raw":"Lake at dusk","rendered":"Lake at dusk"},\
        "source_url":"https://example.com/photo.jpg",\
        "media_type":"image","mime_type":"image/jpeg",\
        "link":"https://example.com/?attachment_id=42","date":"2024-01-01T00:00:00"}
        """
        MockURLProtocol.requestHandler = { request in
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    mediaJSON.data(using: .utf8)!)
        }
        let updated = try await client.updateMediaTitle(id: 42, title: "Lake at dusk")
        #expect(updated.id == 42)
        #expect(updated.title.raw == "Lake at dusk")
    }

    @Test func createAutosaveSendsToPostAutosavesEndpoint() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalAutosaveJSON.data(using: .utf8)!)
        }
        try await client.createAutosave(postID: 10, payload: minimalPayload)
        let path = capturedRequest?.url?.path ?? ""
        #expect(path.contains("posts/10/autosaves"))
        #expect(capturedRequest?.httpMethod == "POST")
    }

    @Test func createPageAutosaveSendsToPageAutosavesEndpoint() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalAutosaveJSON.data(using: .utf8)!)
        }
        try await client.createPageAutosave(postID: 20, payload: minimalPayload)
        let path = capturedRequest?.url?.path ?? ""
        #expect(path.contains("pages/20/autosaves"))
        #expect(capturedRequest?.httpMethod == "POST")
    }

    @Test func autosaveSendsTheAuthorizedJSONPayloadAndIgnoresTheReplyBody() async throws {
        var capturedRequest: URLRequest?
        var bodyData = Data()
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            if let stream = request.httpBodyStream {
                stream.open()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable {
                    let n = stream.read(&buffer, maxLength: buffer.count)
                    if n > 0 { bodyData.append(contentsOf: buffer[..<n]) }
                }
                stream.close()
            }
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    "not json".data(using: .utf8)!)
        }
        try await client.createAutosave(postID: 10, payload: minimalPayload)
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(capturedRequest?.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Basic ") == true)
        let json = try JSONSerialization.jsonObject(with: bodyData) as? [String: Any]
        #expect(json?["title"] as? String == "T")
        #expect(json?["content"] as? String == "C")
    }

    @Test func autosaveFailureIsThrown() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 403, httpVersion: nil, headerFields: nil)!, Data())
        }
        await #expect(throws: APIError.self) { try await client.createPageAutosave(postID: 20, payload: minimalPayload) }
    }

    private static let unfilteredUser = #"{"id":1,"capabilities":{"edit_posts":true,"unfiltered_html":true}}"#
    // WordPress compacts api.w.org relations through its `wp` CURIE.
    private static let postWithUnfilteredAction =
        #"[{"id":7,"_links":{"self":[{"href":"x"}],"wp:action-unfiltered-html":[{"href":"x"}]}}]"#

    private func mockUnfilteredHTML(user: String, posts: String, requests: UnfilteredRequests) {
        MockURLProtocol.requestHandler = { request in
            requests.urls.append(request.url!)
            let body = request.url!.path.hasSuffix("/users/me") ? user : posts
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    body.data(using: .utf8)!)
        }
    }

    final class UnfilteredRequests: @unchecked Sendable { var urls: [URL] = [] }

    @Test func canPostUnfilteredHTMLReadsTheCapabilityThenAPostsActionLink() async throws {
        let requests = UnfilteredRequests()
        mockUnfilteredHTML(user: Self.unfilteredUser, posts: Self.postWithUnfilteredAction, requests: requests)
        #expect(try await client.currentUser().canPostUnfilteredHTML == true)
        #expect(requests.urls.count == 2)
        #expect(requests.urls[0].path.hasSuffix("/users/me"))
        #expect(requests.urls[0].query?.contains("context=edit") == true)
        #expect(requests.urls[1].path.hasSuffix("/posts"))
        let query = requests.urls[1].query ?? ""
        #expect(query.contains("context=edit"))
        #expect(query.contains("_links"))
    }

    @Test func canPostUnfilteredHTMLAcceptsTheUncompactedRelation() async throws {
        let requests = UnfilteredRequests()
        mockUnfilteredHTML(user: Self.unfilteredUser,
                           posts: #"[{"id":7,"_links":{"https://api.w.org/action-unfiltered-html":[{"href":"x"}]}}]"#,
                           requests: requests)
        #expect(try await client.currentUser().canPostUnfilteredHTML == true)
    }

    // Multisite non-super-admins and DISALLOW_UNFILTERED_HTML keep the role capability but lose the permission.
    @Test func canPostUnfilteredHTMLIsFalseWhenThePostHasNoActionLink() async throws {
        let requests = UnfilteredRequests()
        mockUnfilteredHTML(user: Self.unfilteredUser,
                           posts: #"[{"id":7,"_links":{"self":[{"href":"x"}],"wp:action-publish":[{"href":"x"}]}}]"#,
                           requests: requests)
        #expect(try await client.currentUser().canPostUnfilteredHTML == false)
    }

    @Test func canPostUnfilteredHTMLFallsBackToTheCapabilityWithNoPosts() async throws {
        let requests = UnfilteredRequests()
        mockUnfilteredHTML(user: Self.unfilteredUser, posts: "[]", requests: requests)
        #expect(try await client.currentUser().canPostUnfilteredHTML == true)
    }

    // A plugin on siolon.com adds `can_runPHP` with a string value.
    @Test func canPostUnfilteredHTMLIgnoresAPluginCapabilityThatIsNotABool() async throws {
        let requests = UnfilteredRequests()
        mockUnfilteredHTML(user: #"{"id":1,"capabilities":{"can_runPHP":"1","unfiltered_html":true}}"#,
                           posts: Self.postWithUnfilteredAction, requests: requests)
        #expect(try await client.currentUser().canPostUnfilteredHTML == true)
    }

    @Test func canPostUnfilteredHTMLIsFalseWithoutTheCapability() async throws {
        let requests = UnfilteredRequests()
        mockUnfilteredHTML(user: #"{"id":1,"capabilities":{"edit_posts":true}}"#,
                           posts: Self.postWithUnfilteredAction, requests: requests)
        #expect(try await client.currentUser().canPostUnfilteredHTML == false)
        #expect(requests.urls.count == 1)
    }

    @Test func currentUserDecodesIDAndCapability() async throws {
        let requests = UnfilteredRequests()
        mockUnfilteredHTML(user: #"{"id":7,"capabilities":{"unfiltered_html":true}}"#,
                           posts: Self.postWithUnfilteredAction, requests: requests)
        #expect(try await client.currentUser() == CurrentUserInfo(id: 7, canPostUnfilteredHTML: true))
    }

    @Test func currentUserKeepsTheIDWithoutTheCapability() async throws {
        let requests = UnfilteredRequests()
        mockUnfilteredHTML(user: #"{"id":7,"capabilities":{}}"#, posts: "[]", requests: requests)
        #expect(try await client.currentUser() == CurrentUserInfo(id: 7, canPostUnfilteredHTML: false))
    }

    @Test func currentUserKeepsTheIDWhenThePostsCheckFails() async throws {
        MockURLProtocol.requestHandler = { request in
            let isUser = request.url!.path.hasSuffix("/users/me")
            return (HTTPURLResponse(url: request.url!, statusCode: isUser ? 200 : 500, httpVersion: nil, headerFields: nil)!,
                    (isUser ? Self.unfilteredUser : "").data(using: .utf8)!)
        }
        let user = try await client.currentUser()
        #expect(user.id == 1)
        #expect(user.canPostUnfilteredHTML == nil)
    }

    @Test func fetchSiteProfileDecodesTheNameAndIcon() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    #"{"name":"Tom &amp; Jerry","site_icon_url":"https:\/\/cdn.example.com\/icon.png","timezone_string":"Europe\/Berlin","gmt_offset":1}"#.data(using: .utf8)!)
        }
        let profile = try await client.fetchSiteProfile()
        #expect(profile == SiteProfile(name: "Tom & Jerry", iconURL: URL(string: "https://cdn.example.com/icon.png"),
                                       timeZoneID: "Europe/Berlin", gmtOffsetSeconds: 3600))
        #expect(capturedRequest?.url?.absoluteString == "https://example.com/wp-json/?_fields=name,site_icon_url,timezone_string,gmt_offset")
    }

    @Test func fetchSiteProfileTreatsEmptyAsNil() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
             #"{"name":"","site_icon_url":""}"#.data(using: .utf8)!)
        }
        #expect(try await client.fetchSiteProfile() == SiteProfile())
    }

    @Test func fetchAllCategoriesHitsCategoriesEndpointWithPerPage100() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                                    headerFields: ["X-WP-TotalPages": "1"])!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.fetchAllCategories()
        #expect(capturedRequest?.url?.query?.contains("per_page=100") == true)
        #expect(capturedRequest?.url?.path.contains("/categories") == true)
    }

    @Test func fetchAllCategoriesPaginatesAcrossMultiplePages() async throws {
        var requestedPages: [String] = []
        MockURLProtocol.requestHandler = { request in
            let pageParam = request.url?.query?
                .components(separatedBy: "&")
                .first(where: { $0.hasPrefix("page=") })?
                .replacingOccurrences(of: "page=", with: "") ?? "1"
            requestedPages.append(pageParam)
            let json = pageParam == "1"
                ? "[{\"id\":1,\"name\":\"Tech\",\"slug\":\"tech\",\"count\":5,\"parent\":0}]"
                : "[{\"id\":2,\"name\":\"News\",\"slug\":\"news\",\"count\":2,\"parent\":0}]"
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                                    headerFields: ["X-WP-TotalPages": "2"])!,
                    json.data(using: .utf8)!)
        }
        let categories = try await client.fetchAllCategories()
        #expect(requestedPages == ["1", "2"])
        #expect(categories.count == 2)
        #expect(categories[0].id == 1)
        #expect(categories[1].id == 2)
    }

    @Test func fetchAllTagsHitsTagsEndpointWithPerPage100() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                                    headerFields: ["X-WP-TotalPages": "1"])!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.fetchAllTags()
        #expect(capturedRequest?.url?.query?.contains("per_page=100") == true)
        #expect(capturedRequest?.url?.path.contains("/tags") == true)
    }

    @Test func fetchAllTagsPaginatesAcrossMultiplePages() async throws {
        var requestedPages: [String] = []
        MockURLProtocol.requestHandler = { request in
            let pageParam = request.url?.query?
                .components(separatedBy: "&")
                .first(where: { $0.hasPrefix("page=") })?
                .replacingOccurrences(of: "page=", with: "") ?? "1"
            requestedPages.append(pageParam)
            let json = pageParam == "1"
                ? "[{\"id\":3,\"name\":\"swift\",\"slug\":\"swift\",\"count\":10}]"
                : "[{\"id\":4,\"name\":\"ios\",\"slug\":\"ios\",\"count\":7}]"
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                                    headerFields: ["X-WP-TotalPages": "2"])!,
                    json.data(using: .utf8)!)
        }
        let tags = try await client.fetchAllTags()
        #expect(requestedPages == ["1", "2"])
        #expect(tags.count == 2)
        #expect(tags[0].id == 3)
        #expect(tags[1].id == 4)
    }

    @Test func createCategoryUsesPostMethodOnCategoriesEndpoint() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalCategoryJSON.data(using: .utf8)!)
        }
        _ = try await client.createCategory(name: "Tech")
        #expect(capturedRequest?.httpMethod == "POST")
        #expect(capturedRequest?.url?.path.contains("/categories") == true)
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Type") == "application/json")
    }

    @Test func createTagUsesPostMethodOnTagsEndpoint() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalTagJSON.data(using: .utf8)!)
        }
        _ = try await client.createTag(name: "swift")
        #expect(capturedRequest?.httpMethod == "POST")
        #expect(capturedRequest?.url?.path.contains("/tags") == true)
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Type") == "application/json")
    }

    @Test func createTagUsesTheExistingTermWhenWordPressSaysItExists() async throws {
        var requests: [String] = []
        MockURLProtocol.requestHandler = { request in
            requests.append("\(request.httpMethod ?? "") \(request.url?.path ?? "")")
            if request.httpMethod == "POST" {
                let body = #"{"code":"term_exists","message":"A term with the name provided already exists in this taxonomy.","data":{"status":400,"term_id":7}}"#
                return (HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
            }
            let tag = #"{"id":7,"name":"Swift","slug":"swift","count":3}"#
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(tag.utf8))
        }
        let tag = try await client.createTag(name: "swift")
        #expect(tag.id == 7)
        #expect(tag.name == "Swift")
        #expect(requests.count == 2)
        #expect(requests.last?.hasPrefix("GET ") == true)
        #expect(requests.last?.hasSuffix("/tags/7") == true)
    }

    @Test func createCategoryUsesTheExistingTermWhenWordPressSaysItExists() async throws {
        var requests: [String] = []
        MockURLProtocol.requestHandler = { request in
            requests.append("\(request.httpMethod ?? "") \(request.url?.path ?? "")")
            if request.httpMethod == "POST" {
                let body = #"{"code":"term_exists","message":"exists","data":{"status":400,"term_id":4}}"#
                return (HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
            }
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalCategoryJSON.data(using: .utf8)!)
        }
        let category = try await client.createCategory(name: "tech")
        #expect(category.name == "Tech")
        #expect(requests.count == 2)
        #expect(requests.last?.hasSuffix("/categories/4") == true)
    }

    @Test func createTagRethrowsTermExistsWithoutATermID() async throws {
        var requests = 0
        MockURLProtocol.requestHandler = { request in
            requests += 1
            let body = #"{"code":"term_exists","message":"exists","data":{"status":400}}"#
            return (HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }
        await #expect(throws: APIError.self) { try await client.createTag(name: "swift") }
        #expect(requests == 1)
    }

    @Test func createCategoryRethrowsAnyOtherRejection() async throws {
        MockURLProtocol.requestHandler = { request in
            let body = #"{"code":"rest_cannot_create","message":"Sorry, you are not allowed to create terms in this taxonomy.","data":{"status":403}}"#
            return (HTTPURLResponse(url: request.url!, statusCode: 403, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }
        await #expect(throws: APIError.self) { try await client.createCategory(name: "Tech") }
    }

    // MARK: - §2.2 Response handling & error mapping

    @Test func httpErrorPreservesStatusCode() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!,
             "Not Found".data(using: .utf8)!)
        }
        do {
            _ = try await client.fetchPosts()
            Issue.record("Expected APIError.httpError to be thrown")
        } catch let error as APIError {
            guard case .httpError(let code, _) = error else {
                Issue.record("Expected httpError, got \(error)")
                return
            }
            #expect(code == 404)
        } catch {
            Issue.record("Expected APIError, got \(error)")
        }
    }

    @Test func httpErrorPreservesBodyString() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!,
             "Bad Request".data(using: .utf8)!)
        }
        do {
            _ = try await client.fetchPosts()
            Issue.record("Expected APIError.httpError to be thrown")
        } catch let error as APIError {
            guard case .httpError(let code, let body) = error else {
                Issue.record("Expected httpError, got \(error)")
                return
            }
            #expect(code == 400)
            #expect(body == "Bad Request")
        } catch {
            Issue.record("Expected APIError, got \(error)")
        }
    }

    @Test func nonUtf8ResponseBodyBecomesEmptyString() async throws {
        MockURLProtocol.requestHandler = { request in
            // 0xFF 0xFE is not valid UTF-8
            (HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!,
             Data([0xFF, 0xFE]))
        }
        do {
            _ = try await client.fetchPosts()
            Issue.record("Expected APIError.httpError to be thrown")
        } catch let error as APIError {
            guard case .httpError(_, let body) = error else {
                Issue.record("Expected httpError, got \(error)")
                return
            }
            #expect(body == "")
        } catch {
            Issue.record("Expected APIError, got \(error)")
        }
    }

    @Test func successWithMalformedJsonThrowsDecodingError() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
             "{not valid json!!!".data(using: .utf8)!)
        }
        do {
            _ = try await client.fetchPosts()
            Issue.record("Expected APIError.decodingError to be thrown")
        } catch let error as APIError {
            if case .httpError = error {
                Issue.record("Expected decodingError, not httpError — malformed JSON on 200 should decode, not fail HTTP check")
            } else if case .decodingError = error {
                // Pass
            } else {
                Issue.record("Expected decodingError, got \(error)")
            }
        } catch {
            Issue.record("Expected APIError, got \(error)")
        }
    }

    @Test func phpWarningAheadOfJSONExplainsThePluginCause() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                             headerFields: ["Content-Type": "application/json; charset=UTF-8"])!,
             "Deprecated: Creation of dynamic property in /wp-content/plugins/x.php on line 12\n[]".data(using: .utf8)!)
        }
        await #expect {
            _ = try await client.fetchPosts()
        } throws: { error in
            guard let apiError = error as? APIError, case .decodingError = apiError else { return false }
            return apiError.errorDescription == "WordPress sent a reply Quill couldn't read. A plugin or theme may be adding text to it."
        }
    }

    @Test func networkFailureThrowsNetworkError() async throws {
        MockURLProtocol.requestHandler = { _ in
            throw URLError(.timedOut)
        }
        do {
            _ = try await client.fetchPosts()
            Issue.record("Expected APIError.networkError to be thrown")
        } catch let error as APIError {
            if case .networkError = error { /* pass */ }
            else { Issue.record("Expected networkError, got \(error)") }
        } catch {
            Issue.record("Expected APIError.networkError, got \(error)")
        }
    }

    @Test func urlErrorCancelledRethrowsAsCancellationError() async throws {
        MockURLProtocol.requestHandler = { _ in
            throw URLError(.cancelled)
        }
        do {
            _ = try await client.fetchPosts()
            Issue.record("Expected CancellationError to be thrown")
        } catch is CancellationError {
            // Pass — URLError(.cancelled) must be rethrown as CancellationError, not wrapped in APIError
        } catch let error as APIError {
            Issue.record("URLError(.cancelled) must not be wrapped in APIError; got \(error)")
        } catch {
            Issue.record("Expected CancellationError, got \(error)")
        }
    }

    // MARK: - §2.3 searchLinks extensions

    @Test func searchLinksAllSubrequestsFailThrows() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!,
             Data())
        }
        await #expect(throws: APIError.self) { try await client.searchLinks(query: "test") }
    }

    @Test func searchLinksPageSubtypeMapsToPageType() async throws {
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            let path = request.url?.path ?? ""
            let query = request.url?.query ?? ""
            if path.contains("/search") && query.contains("type=post") {
                let json = """
                [{"id":2,"title":"About","url":"https://example.com/about","type":"post","subtype":"page"}]
                """.data(using: .utf8)!
                return (response, json)
            }
            return (response, "[]".data(using: .utf8)!)
        }
        let results = try await client.searchLinks(query: "about")
        #expect(results.count == 1)
        #expect(results[0].type == .page)
    }

    @Test func searchLinksPostTagTaxonomyMapsToTagType() async throws {
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            let path = request.url?.path ?? ""
            let query = request.url?.query ?? ""
            if path.contains("/search") && query.contains("type=term") {
                let json = """
                [{"id":4,"title":"swift","url":"https://example.com/tag/swift","type":"post_tag"}]
                """.data(using: .utf8)!
                return (response, json)
            }
            return (response, "[]".data(using: .utf8)!)
        }
        let results = try await client.searchLinks(query: "swift")
        #expect(results.count == 1)
        #expect(results[0].type == .tag)
    }

    @Test func searchLinksUnknownTermTypeFallsToCategory() async throws {
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            let path = request.url?.path ?? ""
            let query = request.url?.query ?? ""
            if path.contains("/search") && query.contains("type=term") {
                // Only "post_tag" maps to .tag; any other taxonomy falls through to .category
                let json = """
                [{"id":9,"title":"misc","url":"https://example.com/misc","type":"unknown_type"}]
                """.data(using: .utf8)!
                return (response, json)
            }
            return (response, "[]".data(using: .utf8)!)
        }
        let results = try await client.searchLinks(query: "misc")
        #expect(results.count == 1)
        #expect(results[0].type == .category)
    }

    // MARK: - Filename sanitization

    @Test func sanitizeFilenamePassesThroughNormal() {
        #expect(WordPressClient.sanitizeFilename("photo.jpg") == "photo.jpg")
    }

    @Test func sanitizeFilenameReplacesQuotesAndBackslashes() {
        #expect(WordPressClient.sanitizeFilename("weird \"name\".jpg") == "weird -name-.jpg")
        #expect(WordPressClient.sanitizeFilename("back\\slash.jpg") == "back-slash.jpg")
    }

    @Test func sanitizeFilenameReplacesControlChars() {
        #expect(WordPressClient.sanitizeFilename("bad\nname.jpg") == "bad-name.jpg")
        #expect(WordPressClient.sanitizeFilename("file\u{0001}name.jpg") == "file-name.jpg")
    }

    @Test func sanitizeFilenamePreservesUnicode() {
        #expect(WordPressClient.sanitizeFilename("café.jpg") == "café.jpg")
    }

    @Test func sanitizeFilenameNormalizesUnicodeSpaces() {
        #expect(WordPressClient.sanitizeFilename("ai-writing 9.06.39\u{202F}PM.png") == "ai-writing 9.06.39 PM.png")
        #expect(WordPressClient.sanitizeFilename("file\u{00A0}name.jpg") == "file name.jpg")
    }

    @Test func sanitizeFilenameHandlesEmptyStem() {
        #expect(WordPressClient.sanitizeFilename("   .png") == "upload.png")
    }

    @Test func uploadMediaSanitizesFilenameInContentDisposition() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        try Data([0xFF, 0xD8]).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }
        _ = try await client.uploadMedia(fileURL: tmp, filename: "weird \"name\".jpg", mimeType: "image/jpeg")
        let disposition = capturedRequest?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        #expect(disposition.contains("filename=\"weird -name-.jpg\""))
    }

    @Test func uploadMediaStreamsFromFileNotHttpBody() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    minimalMediaJSON.data(using: .utf8)!)
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let media = try await client.uploadMedia(fileURL: tmp, filename: "test.png", mimeType: "image/png")
        #expect(capturedRequest?.httpBody == nil)
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Type") == "image/png")
        #expect(capturedRequest?.value(forHTTPHeaderField: "Content-Disposition")?.contains("filename=\"test.png\"") == true)
        #expect(media.id == 5)
    }

    @Test func searchLinksPostsFailWhileTermsSucceed() async throws {
        MockURLProtocol.requestHandler = { request in
            let path = request.url?.path ?? ""
            let query = request.url?.query ?? ""
            if path.contains("/search") && query.contains("type=post") {
                return (HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!,
                        Data())
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if path.contains("/search") && query.contains("type=term") {
                let json = """
                [{"id":3,"title":"Tech","url":"https://example.com/category/tech","type":"category"}]
                """.data(using: .utf8)!
                return (response, json)
            }
            return (response, "[]".data(using: .utf8)!)
        }
        let results = try await client.searchLinks(query: "tech")
        #expect(results.count == 1)
        #expect(results[0].type == .category)
    }

    // fetchAllPosts must include _fields so the list payload omits content/excerpt.
    // If _fields is removed, list fetches become 10–100× larger and the decoded posts
    // will have content that was never meant to be cached (regression from H3 fix).
    @Test func fetchAllPostsRequestIncludesFieldsFilter() async throws {
        var capturedQuery: String?
        let fieldFilteredJSON = """
        [{"id":1,"type":"post","title":{"rendered":"Hello"},"status":"publish",
          "date":"2024-01-01T00:00:00","modified":"2024-01-01T00:00:00",
          "slug":"hello","link":"https://example.com/hello"}]
        """.data(using: .utf8)!

        MockURLProtocol.requestHandler = { request in
            capturedQuery = request.url?.query
            let headers = ["X-WP-TotalPages": "1"]
            let response = HTTPURLResponse(url: request.url!, statusCode: 200,
                                           httpVersion: nil, headerFields: headers)!
            return (response, fieldFilteredJSON)
        }

        _ = try await client.fetchAllPosts()
        #expect(capturedQuery?.contains("_fields=") == true)
    }

    // fetchPost must NOT include _fields — it must return full content for the editor.
    // If _fields is accidentally added here, post content will be empty when opening a post.
    @Test func fetchPostRequestOmitsFieldsFilter() async throws {
        var capturedQuery: String?
        MockURLProtocol.requestHandler = { request in
            capturedQuery = request.url?.query
            let response = HTTPURLResponse(url: request.url!, statusCode: 200,
                                           httpVersion: nil, headerFields: nil)!
            return (response, minimalPostJSON.data(using: .utf8)!)
        }

        _ = try await client.fetchPost(id: 1)
        #expect(capturedQuery?.contains("_fields=") != true)
    }

    // MARK: - Media filters

    @Test func fetchMediaOmitsFilterParamsByDefault() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200,
                                    httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.fetchMedia()
        let query = capturedRequest?.url?.query ?? ""
        #expect(query.contains("context=edit"))
        #expect(query.contains("media_type=") == false)
        #expect(query.contains("search=") == false)
    }

    @Test func fetchMediaSendsMediaTypeAndSearch() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200,
                                    httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.fetchMedia(mediaType: "image", search: "sunset")
        let query = capturedRequest?.url?.query ?? ""
        #expect(query.contains("media_type=image"))
        #expect(query.contains("search=sunset"))
    }

    @Test func fetchMediaTreatsEmptyFilterStringsAsAbsent() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200,
                                    httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        _ = try await client.fetchMedia(mediaType: "", search: "")
        let query = capturedRequest?.url?.query ?? ""
        #expect(query.contains("media_type=") == false)
        #expect(query.contains("search=") == false)
    }

    // GallerySheet loops until a page holds an image; a dropped `page` never terminates.
    @Test func fetchMediaSendsTheRequestedPageAndPageSize() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200,
                                    httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        func value(_ name: String) -> String? {
            guard let url = capturedRequest?.url else { return nil }
            return URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == name }?.value
        }

        _ = try await client.fetchMedia(page: 1, perPage: 30)
        #expect(value("page") == "1")
        #expect(value("per_page") == "30")

        _ = try await client.fetchMedia(page: 4, perPage: 30, mediaType: "image")
        #expect(value("page") == "4")
        #expect(value("per_page") == "30")
        #expect(value("media_type") == "image")
    }

    // MediaLibraryView pages by offset because it mutates its own window.
    @Test func fetchMediaOmitsOffsetUnlessAsked() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200,
                                    httpVersion: nil, headerFields: nil)!,
                    "[]".data(using: .utf8)!)
        }
        func value(_ name: String) -> String? {
            guard let url = capturedRequest?.url else { return nil }
            return URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == name }?.value
        }

        _ = try await client.fetchMedia(perPage: 30)
        #expect(value("offset") == nil)

        _ = try await client.fetchMedia(perPage: 30, offset: 29)
        #expect(value("offset") == "29")
        #expect(value("per_page") == "30")
    }

    // MARK: - Synced patterns

    private func respondWithPatterns(_ json: String) {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(json.utf8))
        }
    }

    @Test func fetchSyncedPatternsAsksForPublishedPatternsInViewContext() async throws {
        nonisolated(unsafe) var captured: URLRequest?
        MockURLProtocol.requestHandler = { request in
            captured = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data("[]".utf8))
        }
        _ = try await client.fetchSyncedPatterns(ids: [123, 45])
        let url = try #require(captured?.url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) in items.first { $0.name == name }?.value }
        #expect(url.path == "/wp-json/wp/v2/blocks")
        #expect(value("include") == "123,45")
        #expect(value("per_page") == "2")
        #expect(value("status") == "publish")
        #expect(value("context") == nil, "edit context drops patterns the user can't edit")
        #expect(value("_fields") == "id,title,content.protected")
    }

    @Test func fetchSyncedPatternsSendsNothingForNoIds() async throws {
        nonisolated(unsafe) var requests = 0
        MockURLProtocol.requestHandler = { request in
            requests += 1
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data("[]".utf8))
        }
        #expect(try await client.fetchSyncedPatterns(ids: []).isEmpty)
        #expect(requests == 0)
    }

    @Test func fetchSyncedPatternsBatchesPastOneHundred() async throws {
        nonisolated(unsafe) var queries: [[String: String]] = []
        MockURLProtocol.requestHandler = { request in
            let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            queries.append(Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first }))
            let id = queries.count
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    Data(#"[{"id":\#(id),"title":{"raw":"P"}}]"#.utf8))
        }
        let patterns = try await client.fetchSyncedPatterns(ids: Array(1...150))
        #expect(queries.map { $0["per_page"] } == ["100", "50"])
        #expect(queries.first?["include"] == (1...100).map(String.init).joined(separator: ","))
        #expect(queries.last?["include"] == (101...150).map(String.init).joined(separator: ","))
        #expect(patterns.map(\.id) == [1, 2])
    }

    @Test func fetchSyncedPatternsDecodesRawTitleAndProtection() async throws {
        respondWithPatterns(#"[{"id":1,"title":{"raw":"Newsletter signup"},"content":{"protected":false}},{"id":2,"title":{"raw":"Members"},"content":{"protected":true}}]"#)
        let patterns = try await client.fetchSyncedPatterns(ids: [1, 2])
        #expect(patterns.map(\.id) == [1, 2])
        #expect(patterns.map(\.title) == ["Newsletter signup", "Members"])
        #expect(patterns.map(\.hasPassword) == [false, true])
    }

    @Test func fetchSyncedPatternsDecodesEntitiesInTheTitle() async throws {
        respondWithPatterns(#"[{"id":1,"title":{"raw":"Q&amp;A &#8211; live"}}]"#)
        #expect(try await client.fetchSyncedPatterns(ids: [1]).first?.title == "Q&A \u{2013} live")
    }

    @Test func fetchSyncedPatternsToleratesMissingTitleAndContent() async throws {
        respondWithPatterns(#"[{"id":1,"title":{},"content":{}},{"id":2}]"#)
        let patterns = try await client.fetchSyncedPatterns(ids: [1, 2])
        #expect(patterns.map(\.title) == ["", ""])
        #expect(patterns.map(\.hasPassword) == [false, false])
    }

    @Test func fetchSyncedPatternsThrowsHTTPError() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!,
             #"{"code":"rest_no_route"}"#.data(using: .utf8)!)
        }
        do {
            _ = try await client.fetchSyncedPatterns(ids: [1])
            Issue.record("Expected APIError.httpError to be thrown")
        } catch let error as APIError {
            guard case .httpError(let code, _) = error else {
                Issue.record("Expected httpError, got \(error)")
                return
            }
            #expect(code == 404)
        }
    }

    @Test func syncedPatternEditURLAtDomainRoot() {
        #expect(client.syncedPatternEditURL(id: 123)?.absoluteString == "https://example.com/wp-admin/post.php?post=123&action=edit")
    }

    @Test func syncedPatternEditURLInSubdirectory() {
        let blog = WordPressClient(credentials: Credentials(
            siteURL: URL(string: "https://example.com/blog/")!, username: "user", appPassword: "pass"))
        #expect(blog.syncedPatternEditURL(id: 123)?.absoluteString == "https://example.com/blog/wp-admin/post.php?post=123&action=edit")
    }
}
