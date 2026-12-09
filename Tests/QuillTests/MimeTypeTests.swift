import Foundation
import Testing
@testable import QuillKit

@Suite struct MimeTypeTests {

    @Test(arguments: [
        ("jpg", "image/jpeg"), ("jpeg", "image/jpeg"),
        ("png", "image/png"), ("gif", "image/gif"), ("webp", "image/webp"),
        ("pdf", "application/pdf"), ("heic", "image/heic"),
        ("tiff", "image/tiff"), ("tif", "image/tiff"),
        // Case-insensitive.
        ("JPG", "image/jpeg"), ("PNG", "image/png"),
        // Unknown or empty falls back rather than guessing.
        ("notarealextension", "application/octet-stream"), ("", "application/octet-stream"),
    ])
    func forExtension(_ ext: String, _ expected: String) {
        #expect(MimeType.forExtension(ext) == expected)
    }

    @Test(arguments: [
        ("/tmp/photo.png", "image/png"),
        ("/tmp/no-extension-file", "application/octet-stream"),
    ])
    func forFileUsesThePathExtension(_ path: String, _ expected: String) {
        #expect(MimeType.forFile(URL(fileURLWithPath: path)) == expected)
    }
}
