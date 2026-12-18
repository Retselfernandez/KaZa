import Foundation
import zlib

enum XLSXError: LocalizedError {
    case invalidArchive
    case unsupportedCompression
    case corruptSheet
    case noRows

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "El archivo Excel no es un .xlsx válido."
        case .unsupportedCompression: return "El .xlsx usa una compresión no soportada."
        case .corruptSheet: return "No se ha podido leer la hoja del Excel."
        case .noRows: return "El Excel no contiene filas con datos."
        }
    }
}

/// Lector mínimo de libros `.xlsx` usando ZIP + zlib nativos de iOS.
/// Extrae las celdas de la primera hoja con datos y las convierte en filas de texto.
enum XLSXReader {

    static func rows(from data: Data) throws -> [[String]] {
        let archive = try ZIPArchive(data: data)

        var sharedStrings: [String] = []
        if let sharedName = archive.names.first(where: { $0.hasSuffix("sharedStrings.xml") }),
           let sharedData = try archive.extract(sharedName) {
            sharedStrings = SharedStringsParser.parse(sharedData)
        }

        let sheetNames = archive.names
            .filter { $0.hasPrefix("xl/worksheets/") && $0.hasSuffix(".xml") }
            .sorted()

        for sheetName in sheetNames {
            guard let sheetData = try archive.extract(sheetName) else { continue }
            let parser = WorksheetParser(sharedStrings: sharedStrings)
            let rows = parser.parse(sheetData)
            if !rows.isEmpty { return rows }
        }
        throw XLSXError.noRows
    }

    // MARK: - XML delegates

    private final class SharedStringsParser: NSObject, XMLParserDelegate {
        private var strings: [String] = []
        private var current = ""
        private var inSI = false
        private var inT = false

        static func parse(_ data: Data) -> [String] {
            let delegate = SharedStringsParser()
            let parser = XMLParser(data: data)
            parser.delegate = delegate
            parser.shouldProcessNamespaces = false
            parser.parse()
            return delegate.strings
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            if elementName == "si" {
                current = ""
                inSI = true
            } else if elementName == "t" && inSI {
                inT = true
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if inT { current += string }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            if elementName == "t" {
                inT = false
            } else if elementName == "si" {
                strings.append(current)
                inSI = false
            }
        }
    }

    private final class WorksheetParser: NSObject, XMLParserDelegate {
        private let sharedStrings: [String]
        private var rows: [[String]] = []
        private var rowCells: [Int: String] = [:]
        private var maxColumn = -1
        private var currentColumn: Int?
        private var cellType: String = "n"
        private var cellValue = ""
        private var capturingV = false
        private var capturingT = false

        init(sharedStrings: [String]) {
            self.sharedStrings = sharedStrings
        }

        func parse(_ data: Data) -> [[String]] {
            let parser = XMLParser(data: data)
            parser.delegate = self
            parser.shouldProcessNamespaces = false
            parser.parse()
            return rows
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            switch elementName {
            case "row":
                rowCells = [:]
                maxColumn = -1
            case "c":
                currentColumn = Self.columnIndex(from: attributeDict["r"] ?? "")
                cellType = attributeDict["t"] ?? "n"
                cellValue = ""
            case "v":
                capturingV = true
            case "t":
                capturingT = true
            default:
                break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if capturingV || capturingT {
                cellValue += string
            }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            switch elementName {
            case "v":
                capturingV = false
            case "t":
                capturingT = false
            case "c":
                let resolved: String
                switch cellType {
                case "s":
                    if let index = Int(cellValue), index >= 0, index < sharedStrings.count {
                        resolved = sharedStrings[index]
                    } else {
                        resolved = ""
                    }
                case "inlineStr", "str":
                    resolved = cellValue
                case "b":
                    resolved = cellValue == "1" ? "TRUE" : "FALSE"
                default:
                    resolved = cellValue
                }
                if let column = currentColumn {
                    rowCells[column] = resolved
                    maxColumn = max(maxColumn, column)
                }
                currentColumn = nil
                cellValue = ""
            case "row":
                if maxColumn >= 0 {
                    var row = [String](repeating: "", count: maxColumn + 1)
                    for (index, value) in rowCells where index >= 0 && index < row.count {
                        row[index] = value
                    }
                    rows.append(row)
                }
                rowCells = [:]
                maxColumn = -1
            default:
                break
            }
        }

        private static func columnIndex(from reference: String) -> Int? {
            var value = 0
            var foundAny = false
            for scalar in reference.unicodeScalars {
                guard scalar.value >= 65, scalar.value <= 90 else { break }
                foundAny = true
                value = value * 26 + Int(scalar.value - 64)
            }
            guard foundAny else { return nil }
            return value - 1
        }
    }
}

// MARK: - ZIP mínimo (EOCD + central directory + deflate con zlib)

private final class ZIPArchive {
    private struct Entry {
        let method: Int
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
    }

    private let bytes: [UInt8]
    private let entries: [String: Entry]
    let names: [String]

    init(data: Data) throws {
        self.bytes = [UInt8](data)
        guard bytes.count >= 22 else { throw XLSXError.invalidArchive }

        // Buscar End Of Central Directory (0x06054b50)
        let minimum = max(0, bytes.count - 22 - 65535)
        var eocd: Int?
        var index = bytes.count - 22
        while index >= minimum {
            if bytes[index] == 0x50, bytes[index + 1] == 0x4B, bytes[index + 2] == 0x05, bytes[index + 3] == 0x06 {
                eocd = index
                break
            }
            index -= 1
        }
        guard let eocd else { throw XLSXError.invalidArchive }

        let totalEntries = Self.le16(bytes, eocd + 10)
        let cdSize = Self.le32(bytes, eocd + 12)
        let cdOffset = Self.le32(bytes, eocd + 16)
        guard totalEntries != 0xFFFF, cdOffset != 0xFFFFFFFF, cdSize != 0xFFFFFFFF else {
            throw XLSXError.unsupportedCompression // ZIP64 no esperado en .xlsx normales
        }
        guard cdOffset >= 0, cdOffset + cdSize <= bytes.count else { throw XLSXError.invalidArchive }

        var parsed: [String: Entry] = [:]
        var cursor = cdOffset
        for _ in 0..<totalEntries {
            guard cursor + 46 <= bytes.count else { break }
            guard bytes[cursor] == 0x50, bytes[cursor + 1] == 0x4B, bytes[cursor + 2] == 0x01, bytes[cursor + 3] == 0x02 else {
                throw XLSXError.invalidArchive
            }
            let method = Self.le16(bytes, cursor + 10)
            let compressed = Self.le32(bytes, cursor + 20)
            let uncompressed = Self.le32(bytes, cursor + 24)
            let nameLength = Self.le16(bytes, cursor + 28)
            let extraLength = Self.le16(bytes, cursor + 30)
            let commentLength = Self.le16(bytes, cursor + 32)
            let localOffset = Self.le32(bytes, cursor + 42)

            let nameStart = cursor + 46
            let nameEnd = nameStart + nameLength
            guard nameEnd <= bytes.count else { break }
            let nameData = Data(bytes[nameStart..<nameEnd])
            let name = String(data: nameData, encoding: .utf8) ?? String(data: nameData, encoding: .isoLatin1) ?? ""
            if !name.hasSuffix("/") {
                parsed[name] = Entry(
                    method: method,
                    compressedSize: compressed,
                    uncompressedSize: uncompressed,
                    localHeaderOffset: localOffset
                )
            }
            cursor = nameEnd + extraLength + commentLength
        }
        self.entries = parsed
        self.names = Array(parsed.keys)
    }

    func extract(_ name: String) throws -> Data? {
        guard let entry = entries[name] else { return nil }
        let offset = entry.localHeaderOffset
        guard offset >= 0, offset + 30 <= bytes.count else { throw XLSXError.invalidArchive }
        guard bytes[offset] == 0x50, bytes[offset + 1] == 0x4B, bytes[offset + 2] == 0x03, bytes[offset + 3] == 0x04 else {
            throw XLSXError.invalidArchive
        }
        let nameLength = Self.le16(bytes, offset + 26)
        let extraLength = Self.le16(bytes, offset + 28)
        let dataStart = offset + 30 + nameLength + extraLength
        let dataEnd = dataStart + entry.compressedSize
        guard dataStart >= 0, dataEnd <= bytes.count else { throw XLSXError.invalidArchive }
        let payload = Data(bytes[dataStart..<dataEnd])

        switch entry.method {
        case 0:
            return payload
        case 8:
            return try Self.inflateRaw(payload)
        default:
            throw XLSXError.unsupportedCompression
        }
    }

    // Helpers little-endian
    private static func le16(_ bytes: [UInt8], _ offset: Int) -> Int {
        guard offset + 1 < bytes.count else { return 0 }
        return Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
    }

    private static func le32(_ bytes: [UInt8], _ offset: Int) -> Int {
        guard offset + 3 < bytes.count else { return 0 }
        let value = UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
        return Int(value)
    }

    private static func inflateRaw(_ data: Data) throws -> Data {
        guard !data.isEmpty else { return Data() }
        let input = [UInt8](data)
        let inputCount = input.count
        var stream = z_stream()
        let initResult = inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard initResult == Z_OK else { throw XLSXError.corruptSheet }
        defer { inflateEnd(&stream) }

        var output = Data()
        var status: Int32 = Z_OK
        let chunkSize = 65_536
        var chunk = [UInt8](repeating: 0, count: chunkSize)

        input.withUnsafeBytes { inputBuffer in
            guard let inputBase = inputBuffer.bindMemory(to: UInt8.self).baseAddress else {
                status = Z_DATA_ERROR
                return
            }
            stream.next_in = UnsafeMutablePointer(mutating: inputBase)
            stream.avail_in = uInt(inputCount)
            while status != Z_STREAM_END {
                let currentChunkStatus: Int32 = chunk.withUnsafeMutableBytes { outputBuffer in
                    stream.next_out = outputBuffer.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(chunkSize)
                    return inflate(&stream, Z_NO_FLUSH)
                }
                let produced = chunkSize - Int(stream.avail_out)
                if produced > 0 {
                    output.append(contentsOf: chunk[0..<produced])
                }
                if currentChunkStatus == Z_STREAM_END {
                    status = Z_STREAM_END
                } else if currentChunkStatus == Z_OK {
                    if stream.avail_in == 0 && produced == 0 {
                        status = Z_BUF_ERROR
                        break
                    }
                } else {
                    status = currentChunkStatus
                    break
                }
            }
        }

        guard status == Z_STREAM_END else { throw XLSXError.corruptSheet }
        return output
    }
}
