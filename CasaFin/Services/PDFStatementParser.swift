import Foundation
import PDFKit
import Vision
import UIKit

enum PDFStatementError: LocalizedError {
    case unreadable
    case noText
    case noTransactions

    var errorDescription: String? {
        switch self {
        case .unreadable: return "No se ha podido abrir el PDF."
        case .noText: return "El PDF no contiene texto legible. Prueba con un extracto digital o exporta CSV/XLSX desde tu banco."
        case .noTransactions: return "No se han encontrado movimientos con fecha e importe en el PDF."
        }
    }
}

/// Importador genérico de extractos PDF: extrae texto con PDFKit y, si la página es una imagen,
/// aplica OCR con Vision. Después detecta líneas con fecha + concepto + importe.
enum PDFStatementParser {
    private static let dateRegex = try! NSRegularExpression(
        pattern: #"(?<!\d)(\d{1,2}[\/.\-]\d{1,2}[\/.\-]\d{2,4}|\d{4}-\d{2}-\d{2})(?!\d)"#
    )
    private static let amountRegex = try! NSRegularExpression(
        pattern: #"(?<![\d.,])(\(?-?(?:\d{1,3}(?:[.\s]\d{3})+|\d+)[.,]\d{1,2}\)?)(?![\d.,])"#
    )

    private static let incomeKeywords = [
        "nomina", "nómina", "salario", "sueldo", "abono", "ingreso", "transferencia recibida",
        "deposito", "depósito", "devolucion", "devolución", "reembolso", "intereses", "dividendo"
    ]

    static func drafts(data: Data, existingKeys: Set<String>) throws -> [CSVTransactionDraft] {
        guard let document = PDFDocument(data: data) else { throw PDFStatementError.unreadable }
        var pageTexts: [String] = []
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index) else { continue }
            let text = page.string ?? ""
            if text.trimmingCharacters(in: .whitespacesAndNewlines).count > 20 {
                pageTexts.append(text)
            } else if let ocr = try? recognizeText(in: page), ocr.trimmingCharacters(in: .whitespacesAndNewlines).count > 10 {
                pageTexts.append(ocr)
            }
        }
        let fullText = pageTexts.joined(separator: "\n")
        guard !fullText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PDFStatementError.noText
        }
        let result = parse(text: fullText, existingKeys: existingKeys)
        guard !result.isEmpty else { throw PDFStatementError.noTransactions }
        return result
    }

    // MARK: - OCR fallback

    private static func recognizeText(in page: PDFPage) throws -> String {
        let bounds = page.bounds(for: .mediaBox)
        let scale: CGFloat = 2.5
        let size = CGSize(width: max(bounds.width * scale, 1), height: max(bounds.height * scale, 1))
        let image = page.thumbnail(of: size, for: .mediaBox)
        guard let cgImage = image.cgImage else { return "" }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["es-ES", "en-US"]
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try handler.perform([request])

        let observations = (request.results ?? []).sorted { lhs, rhs in
            let yDiff = lhs.boundingBox.midY - rhs.boundingBox.midY
            if abs(yDiff) > 0.008 { return yDiff > 0 }
            return lhs.boundingBox.minX < rhs.boundingBox.minX
        }
        return observations
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }

    // MARK: - Text → drafts

    static func parse(text: String, existingKeys: Set<String> = []) -> [CSVTransactionDraft] {
        var drafts: [CSVTransactionDraft] = []
        var seen = existingKeys

        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let ns = trimmed as NSString
            let fullRange = NSRange(location: 0, length: ns.length)

            guard let dateMatch = dateRegex.firstMatch(in: trimmed, range: fullRange) else { continue }
            let dateString = ns.substring(with: dateMatch.range)
            guard let date = CSVService.parseDate(dateString) else { continue }

            // Quitar la fecha antes de buscar importes
            var working = ns.replacingCharacters(in: dateMatch.range, with: " ")
            let workingNS = working as NSString
            let workingRange = NSRange(location: 0, length: workingNS.length)
            let amountMatches = amountRegex.matches(in: working, range: workingRange)
            guard !amountMatches.isEmpty else { continue }

            let candidates: [(range: NSRange, raw: String, value: Double)] = amountMatches.compactMap { match in
                let raw = workingNS.substring(with: match.range)
                guard let value = CSVService.parseAmount(raw), value != 0 else { return nil }
                return (match.range, raw, value)
            }
            guard !candidates.isEmpty else { continue }

            // Preferir el último importe con signo negativo; si hay dos columnas (importe + saldo),
            // el penúltimo suele ser el movimiento y el último el saldo.
            let chosen: (range: NSRange, raw: String, value: Double)
            if let negative = candidates.last(where: { $0.value < 0 }) {
                chosen = negative
            } else if candidates.count >= 2 {
                chosen = candidates[candidates.count - 2]
            } else {
                chosen = candidates[0]
            }

            // Construir el concepto eliminando importes y fecha
            var conceptText = working
            for candidate in candidates.sorted(by: { $0.range.location > $1.range.location }) {
                if let range = Range(candidate.range, in: conceptText) {
                    conceptText.replaceSubrange(range, with: " ")
                }
            }
            let concept = conceptText
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–—:;|·")))
            let cleanConcept = concept.isEmpty ? "Movimiento PDF" : String(concept.prefix(120))

            var signedAmount = chosen.value
            if signedAmount > 0 {
                let normalized = cleanConcept.lowercased().folding(options: [.diacriticInsensitive], locale: Locale(identifier: "es_ES"))
                let looksLikeIncome = incomeKeywords.contains { normalized.contains($0) }
                if !looksLikeIncome && chosen.raw.contains("(") == false && !chosen.raw.contains("-") {
                    // Los extractos PDF suelen mostrar los cargos sin signo negativo.
                    signedAmount = -abs(signedAmount)
                }
            }

            let category = CSVService.guessCategory(concept: cleanConcept, amount: signedAmount)
            let key = CSVService.transactionKey(date: date, concept: cleanConcept, amount: signedAmount, note: "", isFixed: false)
            let duplicate = seen.contains(key)
            seen.insert(key)

            drafts.append(CSVTransactionDraft(
                date: date,
                concept: cleanConcept,
                amount: signedAmount,
                category: category,
                isDuplicate: duplicate,
                selected: !duplicate
            ))
        }
        return drafts
    }
}
