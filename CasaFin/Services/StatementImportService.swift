import Foundation
import UniformTypeIdentifiers

enum StatementImportError: LocalizedError {
    case unreadableFile
    case unsupportedFormat

    var errorDescription: String? {
        switch self {
        case .unreadableFile: return "No se ha podido leer el archivo. Comprueba que sea CSV, TSV, PDF o XLSX válido."
        case .unsupportedFormat: return "Formato no soportado. Usa CSV, TSV, PDF digital/escaneado o Excel (.xlsx)."
        }
    }
}

enum StatementImportService {
    /// Tipos aceptados por los selectores de archivo de la app.
    static var allowedContentTypes: [UTType] {
        var types: [UTType] = [.commaSeparatedText, .tabSeparatedText, .plainText, .pdf, .spreadsheet]
        if let xlsx = UTType(filenameExtension: "xlsx"), !types.contains(where: { $0.identifier == xlsx.identifier }) {
            types.append(xlsx)
        }
        return types
    }

    /// Carga un extracto bancario (CSV/TSV/TXT, PDF o XLSX) y devuelve los borradores para la vista previa.
    static func drafts(from url: URL, existingKeys: Set<String>) async throws -> [CSVTransactionDraft] {
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url) else { throw StatementImportError.unreadableFile }
        let ext = url.pathExtension.lowercased()

        return try await Task.detached(priority: .userInitiated) {
            switch ext {
            case "pdf":
                return try PDFStatementParser.drafts(data: data, existingKeys: existingKeys)
            case "xlsx":
                let rows = try XLSXReader.rows(from: data)
                return try CSVService.parseTransactions(rows: rows, existingKeys: existingKeys)
            case "csv", "tsv", "txt":
                guard let text = CSVService.decodeText(data) else { throw StatementImportError.unreadableFile }
                return try CSVService.parseTransactions(text: text, existingKeys: existingKeys)
            default:
                // Detectar por contenido: ZIP (xlsx) o texto (csv/tsv)
                if data.starts(with: [0x50, 0x4B]) {
                    let rows = try XLSXReader.rows(from: data)
                    return try CSVService.parseTransactions(rows: rows, existingKeys: existingKeys)
                }
                if let text = CSVService.decodeText(data), text.contains(";") || text.contains(",") || text.contains("\t") {
                    return try CSVService.parseTransactions(text: text, existingKeys: existingKeys)
                }
                throw StatementImportError.unsupportedFormat
            }
        }.value
    }
}
