import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct CSVTransactionDraft: Identifiable, Equatable {
    let id = UUID()
    var date: Date
    var concept: String
    /// Importe con signo: positivo ingreso, negativo gasto.
    var amount: Double
    var category: String
    var isDuplicate: Bool
    var selected: Bool
}

enum CSVError: LocalizedError {
    case unreadable
    case empty
    case noTransactions

    var errorDescription: String? {
        switch self {
        case .unreadable: return "No se ha podido leer el archivo como CSV de texto."
        case .empty: return "El archivo CSV está vacío."
        case .noTransactions: return "No se han encontrado movimientos válidos en el CSV."
        }
    }
}

struct CSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText, .plainText] }

    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CSVError.unreadable }
        self.text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        // BOM para que Excel reconozca UTF-8 y muestre bien los acentos.
        let data = Data(("\u{FEFF}" + text).utf8)
        return FileWrapper(regularFileWithContents: data)
    }
}

enum CSVService {
    private static let dateKeywords = ["fecha", "date", "f. valor", "fecha valor", "fecha operacion", "fecha operación"]
    private static let conceptKeywords = ["concepto", "concept", "descripcion", "descripción", "detalle", "movimiento", "comercio"]
    private static let amountKeywords = ["importe", "amount", "importe eur", "cantidad", "monto", "total"]
    private static let categoryKeywords = ["categoria", "categoría", "category"]
    private static let fixedKeywords = ["fijo", "fixed"]
    private static let noteKeywords = ["nota", "note", "observaciones"]

    // MARK: - Read / decode

    static func decodeText(_ data: Data) -> String? {
        if let utf8 = String(data: data, encoding: .utf8) { return utf8 }
        if let utf16 = String(data: data, encoding: .utf16) { return utf16 }
        if let latin1 = String(data: data, encoding: .isoLatin1) { return latin1 }
        return String(data: data, encoding: .windowsCP1252)
    }

    // MARK: - CSV parsing

    static func detectDelimiter(in text: String) -> Character {
        let sampleLines = text.split(whereSeparator: \.isNewline).prefix(5).map(String.init)
        let candidates: [Character] = [";", ",", "\t", "|"]
        var best: Character = ";"
        var bestScore = -1
        for candidate in candidates {
            let score = sampleLines.reduce(0) { $0 + countOccurrences(of: candidate, in: $1) }
            if score > bestScore {
                bestScore = score
                best = candidate
            }
        }
        return best
    }

    private static func countOccurrences(of character: Character, in line: String) -> Int {
        var count = 0
        var inQuotes = false
        for char in line {
            if char == "\"" { inQuotes.toggle() }
            else if char == character && !inQuotes { count += 1 }
        }
        return count
    }

    static func parseRows(_ text: String, delimiter: Character) -> [[String]] {
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var inQuotes = false
        var iterator = text.makeIterator()
        var pending: Character?

        func appendField() {
            currentRow.append(currentField)
            currentField = ""
        }

        func appendRow() {
            appendField()
            if currentRow.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) || currentRow.count > 1 {
                rows.append(currentRow)
            }
            currentRow = []
        }

        while let char = pending ?? iterator.next() {
            pending = nil
            if inQuotes {
                if char == "\"" {
                    if let next = iterator.next() {
                        if next == "\"" {
                            currentField.append("\"")
                        } else {
                            inQuotes = false
                            pending = next
                        }
                    } else {
                        inQuotes = false
                    }
                } else {
                    currentField.append(char)
                }
            } else {
                switch char {
                case "\"":
                    inQuotes = true
                case delimiter:
                    appendField()
                case "\n":
                    appendRow()
                case "\r":
                    if let next = iterator.next(), next != "\n" { pending = next }
                    appendRow()
                default:
                    currentField.append(char)
                }
            }
        }
        if !currentField.isEmpty || !currentRow.isEmpty { appendRow() }
        return rows
    }

    // MARK: - Transactions import

    static func parseTransactions(text: String, existingKeys: Set<String> = []) throws -> [CSVTransactionDraft] {
        let normalized = text.replacingOccurrences(of: "\u{FEFF}", with: "")
        let trimmed = normalized.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CSVError.empty }

        let delimiter = detectDelimiter(in: normalized)
        let rows = parseRows(normalized, delimiter: delimiter)
        return try parseTransactions(rows: rows, existingKeys: existingKeys)
    }

    /// Parser común para filas ya extraídas (CSV, XLSX, etc.).
    static func parseTransactions(rows rawRows: [[String]], existingKeys: Set<String> = []) throws -> [CSVTransactionDraft] {
        var rows = rawRows
            .map { $0.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } }
            .filter { $0.contains { !$0.isEmpty } }
        guard !rows.isEmpty else { throw CSVError.empty }

        var dateIdx = 0
        var conceptIdx = 1
        var amountIdx = 2
        var categoryIdx: Int?
        var fixedIdx: Int?
        var noteIdx: Int?
        var startRow = 0

        if let headerRow = detectHeaderIndex(in: rows) {
            let headers = rows[headerRow].map { $0.lowercased() }
            dateIdx = findHeaderIndex(for: dateKeywords, in: headers) ?? 0
            conceptIdx = findHeaderIndex(for: conceptKeywords, in: headers) ?? 1
            amountIdx = findHeaderIndex(for: amountKeywords, in: headers) ?? 2
            categoryIdx = findHeaderIndex(for: categoryKeywords, in: headers)
            fixedIdx = findHeaderIndex(for: fixedKeywords, in: headers)
            noteIdx = findHeaderIndex(for: noteKeywords, in: headers)
            startRow = headerRow + 1
        }

        var drafts: [CSVTransactionDraft] = []
        var seen = existingKeys

        for row in rows.dropFirst(startRow) {
            guard dateIdx < row.count, conceptIdx < row.count, amountIdx < row.count else { continue }
            let dateString = row[dateIdx]
            let concept = row[conceptIdx]
            let amountString = row[amountIdx]
            guard let date = parseDateOrSerial(dateString),
                  !concept.isEmpty,
                  let amount = parseAmount(amountString),
                  amount != 0 else { continue }

            let category: String
            if let categoryIdx, categoryIdx < row.count, !row[categoryIdx].isEmpty {
                category = row[categoryIdx]
            } else {
                category = guessCategory(concept: concept, amount: amount)
            }
            let isFixed = fixedIdx.flatMap { $0 < row.count ? parseBool(row[$0]) : nil } ?? false
            let note = noteIdx.flatMap { $0 < row.count ? row[$0] : nil } ?? ""
            let key = transactionKey(date: date, concept: concept, amount: amount, note: note, isFixed: isFixed)
            let duplicate = seen.contains(key)
            seen.insert(key)

            drafts.append(CSVTransactionDraft(
                date: date,
                concept: concept,
                amount: amount,
                category: category,
                isDuplicate: duplicate,
                selected: !duplicate
            ))
        }

        guard !drafts.isEmpty else { throw CSVError.noTransactions }
        return drafts
    }

    /// Acepta fechas de texto y números de serie de Excel (días desde 1899-12-30).
    static func parseDateOrSerial(_ raw: String) -> Date? {
        if let date = parseDate(raw) { return date }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let serial = Double(value), serial >= 20000, serial <= 80000 else { return nil }
        let timestamp = (serial - 25569.0) * 86400.0
        return Date(timeIntervalSince1970: timestamp)
    }

    private static func detectHeaderIndex(in rows: [[String]]) -> Int? {
        for index in 0..<min(rows.count, 30) {
            let cells = rows[index].map { $0.lowercased() }
            let hasDate = cells.contains { cell in dateKeywords.contains { cell.contains($0) } }
            let hasAmount = cells.contains { cell in amountKeywords.contains { cell.contains($0) } }
            let hasConcept = cells.contains { cell in conceptKeywords.contains { cell.contains($0) } }
            if hasDate && hasAmount && (hasConcept || cells.count >= 3) {
                return index
            }
        }
        return nil
    }

    private static func findHeaderIndex(for keywords: [String], in headers: [String]) -> Int? {
        for keyword in keywords {
            if let exact = headers.firstIndex(where: { $0 == keyword }) { return exact }
        }
        for keyword in keywords {
            if let partial = headers.firstIndex(where: { $0.contains(keyword) }) { return partial }
        }
        return nil
    }

    private static func parseBool(_ raw: String) -> Bool {
        let value = raw.lowercased().trimmingCharacters(in: .whitespaces)
        return value == "1" || value == "true" || value == "sí" || value == "si" || value == "s" || value == "x"
    }

    static func transactionKey(date: Date, concept: String, amount: Double, note: String = "", isFixed: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let day = formatter.string(from: date)
        let normalizedConcept = concept.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let amountText = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), amount)
        return "\(day)|\(normalizedConcept)|\(amountText)|\(note.lowercased())|\(isFixed ? "1" : "0")"
    }

    // MARK: - Expenses CSV export (also used for imported drafts)

    static func transactionsCSV(transactions: [BankTransaction], accountName: String, currency: String) -> String {
        var lines = ["Fecha;Concepto;Importe;Categoria;Fijo;Nota"]
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.locale = Locale(identifier: "es_ES")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        let sorted = transactions.sorted { $0.date < $1.date }
        for tx in sorted {
            let amount = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), tx.amount)
                .replacingOccurrences(of: ".", with: ",")
            let fields = [
                dateFormatter.string(from: tx.date),
                tx.concept,
                amount,
                tx.category,
                tx.isFixed ? "1" : "0",
                tx.note
            ]
            lines.append(fields.map(escape).joined(separator: ";"))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func accountsCSV(accounts: [Account], positions: [BrokerPosition], rates: [CurrencyRate]) -> String {
        var lines = ["Pais;Nombre;Tipo;Moneda;Saldo;SaldoEUR"]
        for account in accounts.sorted(by: { $0.sortOrder < $1.sortOrder }) {
            let native = FinanceEngine.accountNativeValue(account, positions: positions)
            let eur = FinanceEngine.accountValueEUR(account, positions: positions, rates: rates)
            let fields = [
                account.countryCode,
                account.name,
                account.type.title,
                account.currencyCode,
                String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), native).replacingOccurrences(of: ".", with: ","),
                String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), eur).replacingOccurrences(of: ".", with: ",")
            ]
            lines.append(fields.map(escape).joined(separator: ";"))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func escape(_ value: String) -> String {
        if value.contains(";") || value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    // MARK: - Value parsing

    static func parseDate(_ raw: String) -> Date? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        let formats = [
            "yyyy-MM-dd", "yyyy/MM/dd", "yyyy.MM.dd",
            "dd/MM/yyyy", "d/M/yyyy", "dd-MM-yyyy", "d-M-yyyy",
            "dd.MM.yyyy", "d.M.yyyy", "dd/MM/yy", "d/M/yy", "dd-MM-yy",
            "dd/MM/yyyy HH:mm", "dd/MM/yyyy HH:mm:ss", "yyyy-MM-dd HH:mm:ss",
            "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ssZ"
        ]
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "es_ES")
        formatter.timeZone = .current
        formatter.isLenient = false
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: value) { return date }
        }
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: value) { return date }
        if let firstPart = value.split(separator: " ").first {
            formatter.dateFormat = "yyyy-MM-dd"
            if let date = formatter.date(from: String(firstPart)) { return date }
        }
        return nil
    }

    static func parseAmount(_ raw: String) -> Double? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        var negative = false
        if value.hasPrefix("(") && value.hasSuffix(")") {
            negative = true
            value.removeFirst()
            value.removeLast()
        }
        if value.hasPrefix("-") {
            negative.toggle()
            value.removeFirst()
        } else if value.hasPrefix("+") {
            value.removeFirst()
        }
        value = value
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: " ", with: "")
        let allowed = CharacterSet(charactersIn: "0123456789.,-")
        value = String(value.unicodeScalars.filter { allowed.contains($0) })
        guard !value.isEmpty else { return nil }

        let hasComma = value.contains(",")
        let hasDot = value.contains(".")
        var normalized = value

        if hasComma && hasDot {
            let lastComma = value.lastIndex(of: ",")!
            let lastDot = value.lastIndex(of: ".")!
            if lastComma > lastDot {
                normalized = value.replacingOccurrences(of: ".", with: "")
                normalized = normalized.replacingOccurrences(of: ",", with: ".")
            } else {
                normalized = value.replacingOccurrences(of: ",", with: "")
            }
        } else if hasComma {
            let parts = value.split(separator: ",", omittingEmptySubsequences: false)
            if parts.count == 2, let last = parts.last, last.count <= 2 {
                normalized = value.replacingOccurrences(of: ",", with: ".")
            } else {
                normalized = value.replacingOccurrences(of: ",", with: "")
            }
        } else if hasDot {
            let parts = value.split(separator: ".", omittingEmptySubsequences: false)
            if parts.count > 2 {
                let last = parts.last ?? ""
                if last.count <= 2 {
                    normalized = parts.dropLast().joined() + "." + last
                } else {
                    normalized = parts.joined()
                }
            } else if parts.count == 2, let first = parts.first, let last = parts.last,
                      !first.isEmpty, last.count == 3, first.count <= 3 {
                // Formato español de miles: 1.234 -> 1234
                normalized = parts.joined()
            }
        }

        guard let number = Double(normalized) else { return nil }
        return negative ? -abs(number) : number
    }

    // MARK: - Categorization

    static func guessCategory(concept: String, amount: Double) -> String {
        let normalized = concept.lowercased().folding(options: [.diacriticInsensitive], locale: Locale(identifier: "es_ES"))
        if amount >= 0 { return "Ingresos" }
        let rules: [(String, [String])] = [
            ("Alimentación", ["mercadona", "carrefour", "lidl", "aldi", "ahorramas", "consum", "supermercado", "comida", "cena", "restaurante"]),
            ("Vivienda", ["alquiler", "hipoteca", "comunidad", "gastos comunes", "condominio", "apartamento", "inmobiliaria"]),
            ("Suministros", ["luz", "iberdrola", "endesa", "gas", "agua", "telefono", "teléfono", "movistar", "vodafone", "orange", "internet"]),
            ("Transporte", ["transporte", "renfe", "alsa", "bus", "uber", "cabify", "taxi", "gasolina", "combustible", "repsol", "cepsa"]),
            ("Salud", ["farmacia", "medic", "dentista", "clinica", "hospital", "salud"]),
            ("Seguros", ["seguro", "mapfre", "mutua", "allianz", "axa"]),
            ("Deudas", ["prestamo", "préstamo", "cuota", "financiacion", "tarjeta"]),
            ("Ocio", ["netflix", "spotify", "cine", "bar", "cigar", "tabaco", "tarjeta azul", "gimnasio"]),
            ("Compras", ["amazon", "zara", "primark", "decathlon", "ikea", "media markt", "tienda"]),
            ("Educación", ["matricula", "universidad", "curso", "academia", "libro", "tasa", "tie"])
        ]
        for (category, keywords) in rules {
            if keywords.contains(where: { normalized.contains($0.folding(options: [.diacriticInsensitive], locale: Locale(identifier: "es_ES"))) }) {
                return category
            }
        }
        return "Otros"
    }
}
