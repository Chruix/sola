import Compression
import Foundation
import PDFKit
import UIKit

enum AttachmentError: LocalizedError {
    case unreadableFile
    case unsupportedFormat(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "无法读取所选文件。"
        case .unsupportedFormat(let ext):
            return "暂不支持解析 .\(ext) 格式文件（支持图片、PDF、DOCX 及纯文本/代码文件）。"
        }
    }
}

enum AttachmentsService {
    private static let textExtensions: Set<String> = [
        "txt", "md", "markdown", "json", "csv", "xml", "html", "htm", "css",
        "js", "mjs", "ts", "tsx", "jsx", "py", "swift", "go", "rs", "java",
        "kt", "c", "cpp", "h", "hpp", "yaml", "yml", "toml", "sh", "sql", "log",
    ]

    private static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "webp", "gif", "heic", "heif",
    ]

    static func prepareImageAttachment(data: Data, filename: String) -> ChatAttachment? {
        guard let image = UIImage(data: data) else { return nil }
        let resized = resizeIfNeeded(image: image, maxSide: 1600)
        guard let jpegData = resized.jpegData(compressionQuality: 0.82) else { return nil }
        return ChatAttachment(
            kind: .image,
            filename: filename.isEmpty ? "image.jpg" : filename,
            mimeType: "image/jpeg",
            base64Data: jpegData.base64EncodedString(),
            byteSize: jpegData.count
        )
    }

    static func prepareFileAttachment(url: URL) throws -> ChatAttachment {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        guard let data = try? Data(contentsOf: url) else {
            throw AttachmentError.unreadableFile
        }
        let filename = url.lastPathComponent
        let ext = url.pathExtension.lowercased()

        if imageExtensions.contains(ext) {
            guard let img = prepareImageAttachment(data: data, filename: filename) else {
                throw AttachmentError.unreadableFile
            }
            return img
        }

        if ext == "pdf" {
            guard let doc = PDFDocument(data: data) else {
                throw AttachmentError.unreadableFile
            }
            var pages: [String] = []
            for idx in 0..<doc.pageCount {
                if let pageText = doc.page(at: idx)?.string, !pageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    pages.append(pageText)
                }
            }
            let text = pages.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return ChatAttachment(
                kind: .document,
                filename: filename,
                mimeType: "application/pdf",
                extractedText: String(text.prefix(40_000)),
                byteSize: data.count
            )
        }

        if ext == "docx" {
            let text = extractDocxText(from: data)
            return ChatAttachment(
                kind: .document,
                filename: filename,
                mimeType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                extractedText: String(text.prefix(40_000)),
                byteSize: data.count
            )
        }

        if textExtensions.contains(ext) || ext.isEmpty {
            let decoded = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii)
            guard let decoded else { throw AttachmentError.unreadableFile }
            return ChatAttachment(
                kind: .document,
                filename: filename,
                mimeType: "text/plain",
                extractedText: String(decoded.prefix(40_000)),
                byteSize: data.count
            )
        }

        throw AttachmentError.unsupportedFormat(ext)
    }

    static func buildPromptWithDocuments(content: String, attachments: [ChatAttachment]) -> String {
        let docs = attachments.filter { $0.kind == .document && !($0.extractedText ?? "").isEmpty }
        guard !docs.isEmpty else { return content }
        var sections: [String] = []
        for doc in docs {
            if let text = doc.extractedText {
                sections.append("[附件文件：\(doc.filename)]\n\(text)")
            }
        }
        let prefix = sections.joined(separator: "\n\n")
        return content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? prefix
            : "\(prefix)\n\n\(content)"
    }

    private static func resizeIfNeeded(image: UIImage, maxSide: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxSide, longest > 0 else { return image }
        let scale = maxSide / longest
        let target = CGSize(width: floor(size.width * scale), height: floor(size.height * scale))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    // MARK: - Pure Swift DOCX (ZIP + Raw Deflate) Text Extractor

    private static func extractDocxText(from zipData: Data) -> String {
        guard let xmlData = extractZipEntry(named: "word/document.xml", from: zipData),
              let xml = String(data: xmlData, encoding: .utf8) else {
            return ""
        }
        var text = xml
            .replacingOccurrences(of: "</w:p>", with: "\n")
            .replacingOccurrences(of: "</w:tr>", with: "\n")
            .replacingOccurrences(of: "<w:tab/>", with: "\t")
            .replacingOccurrences(of: "<w:br/>", with: "\n")
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = text
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
        return text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private static func extractZipEntry(named targetName: String, from data: Data) -> Data? {
        let bytes = [UInt8](data)
        let count = bytes.count
        var offset = 0

        func readUInt16(_ idx: Int) -> Int {
            guard idx + 2 <= count else { return 0 }
            return Int(bytes[idx]) | (Int(bytes[idx + 1]) << 8)
        }
        func readUInt32(_ idx: Int) -> Int {
            guard idx + 4 <= count else { return 0 }
            return Int(bytes[idx])
                | (Int(bytes[idx + 1]) << 8)
                | (Int(bytes[idx + 2]) << 16)
                | (Int(bytes[idx + 3]) << 24)
        }

        // 查找 End of Central Directory (PK\x05\x06)
        var eocdOffset: Int?
        let minSearch = max(0, count - 65_557)
        if count >= 22 {
            var pos = count - 22
            while pos >= minSearch {
                if bytes[pos] == 0x50 && bytes[pos + 1] == 0x4B && bytes[pos + 2] == 0x05 && bytes[pos + 3] == 0x06 {
                    eocdOffset = pos
                    break
                }
                pos -= 1
            }
        }
        guard let eocd = eocdOffset else { return nil }
        let cdOffset = readUInt32(eocd + 16)
        let cdEntries = readUInt16(eocd + 10)
        offset = cdOffset

        for _ in 0..<cdEntries {
            guard offset + 46 <= count,
                  bytes[offset] == 0x50, bytes[offset + 1] == 0x4B,
                  bytes[offset + 2] == 0x01, bytes[offset + 3] == 0x02 else {
                break
            }
            let method = readUInt16(offset + 10)
            let compSize = readUInt32(offset + 20)
            let uncompSize = readUInt32(offset + 24)
            let nameLen = readUInt16(offset + 28)
            let extraLen = readUInt16(offset + 30)
            let commentLen = readUInt16(offset + 32)
            let localHeaderOffset = readUInt32(offset + 42)

            let nameStart = offset + 46
            let nameEnd = nameStart + nameLen
            guard nameEnd <= count else { break }
            let entryName = String(bytes: bytes[nameStart..<nameEnd], encoding: .utf8) ?? ""

            if entryName == targetName {
                guard localHeaderOffset + 30 <= count,
                      bytes[localHeaderOffset] == 0x50, bytes[localHeaderOffset + 1] == 0x4B else {
                    return nil
                }
                let lNameLen = readUInt16(localHeaderOffset + 26)
                let lExtraLen = readUInt16(localHeaderOffset + 28)
                let dataStart = localHeaderOffset + 30 + lNameLen + lExtraLen
                let dataEnd = dataStart + compSize
                guard dataEnd <= count else { return nil }

                if method == 0 {
                    return Data(bytes[dataStart..<dataEnd])
                } else if method == 8 {
                    let cap = max(uncompSize + 1024, compSize * 6)
                    var dest = Data(count: cap)
                    let decodedCount: Int = dest.withUnsafeMutableBytes { destRaw in
                        data.withUnsafeBytes { srcRaw in
                            guard let dPtr = destRaw.bindMemory(to: UInt8.self).baseAddress,
                                  let sPtr = srcRaw.bindMemory(to: UInt8.self).baseAddress else {
                                return 0
                            }
                            return compression_decode_buffer(
                                dPtr,
                                cap,
                                sPtr.advanced(by: dataStart),
                                compSize,
                                nil,
                                COMPRESSION_ZLIB
                            )
                        }
                    }
                    return decodedCount > 0 ? dest.prefix(decodedCount) : nil
                }
                return nil
            }
            offset = nameEnd + extraLen + commentLen
        }
        return nil
    }
}
