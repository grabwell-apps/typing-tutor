import AppKit
import UniformTypeIdentifiers

/// Reads the text out of a file chosen as a test text: plain text, Word (.docx, .doc), RTF (.rtf, .rtfd),
/// OpenDocument (.odt) or a web page (.html, .htm). Formatting is dropped; the caller cleans the text up.
enum TestTextDocument {
    enum ReadError: Error { case unreadable, empty }

    /// The kinds of file the open panel offers.
    static var contentTypes: [UTType] {
        var types: [UTType] = [.plainText, .rtf, .rtfd, .html]
        for ext in ["docx", "doc", "odt", "htm"] {
            if let type = UTType(filenameExtension: ext), !types.contains(type) { types.append(type) }
        }
        return types
    }

    /// The document type NSAttributedString needs for a file extension, or nil for plain text.
    static func documentType(forExtension ext: String) -> NSAttributedString.DocumentType? {
        switch ext.lowercased() {
        case "docx": return .officeOpenXML
        case "doc": return .docFormat
        case "rtf": return .rtf
        case "rtfd": return .rtfd
        case "odt": return .openDocument
        case "html", "htm": return .html
        default: return nil
        }
    }

    /// The file's text. Throws `ReadError.unreadable` when it can't be read, `.empty` when it has no text.
    /// HTML is parsed by WebKit, so call this on the main thread.
    static func read(_ url: URL) throws -> String {
        let text: String
        if let type = documentType(forExtension: url.pathExtension) {
            var options: [NSAttributedString.DocumentReadingOptionKey: Any] = [.documentType: type]
            if type == .html, let data = try? Data(contentsOf: url), String(data: data, encoding: .utf8) != nil {
                // Valid UTF-8: say so, or pages without a charset tag are read as Latin-1.
                options[.characterEncoding] = String.Encoding.utf8.rawValue
            }
            guard let document = try? NSAttributedString(url: url, options: options, documentAttributes: nil) else {
                throw ReadError.unreadable
            }
            text = document.string
        } else {
            var encoding = String.Encoding.utf8
            guard let plain = (try? String(contentsOf: url, usedEncoding: &encoding))
                    ?? (try? String(contentsOf: url, encoding: .utf8))
                    ?? (try? String(contentsOf: url, encoding: .windowsCP1252)) else {
                throw ReadError.unreadable
            }
            text = plain
        }
        // Attachments (pictures) appear as U+FFFC; they have nothing to type.
        let stripped = text.replacingOccurrences(of: "\u{FFFC}", with: " ")
        guard !stripped.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ReadError.empty }
        return stripped
    }
}
