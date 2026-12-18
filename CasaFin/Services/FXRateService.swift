import Foundation
import SwiftData

enum FXSource: String {
    case live = "En vivo"
    case fallback = "Local"
}

struct FXRefreshResult {
    let rates: [String: Double]
    let source: FXSource
    let message: String
    let updatedAt: Date
}

enum FXError: LocalizedError {
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Respuesta inválida del servicio de tasas."
        }
    }
}

struct FXRateService {
    static let endpoint = URL(string: "https://open.er-api.com/v6/latest/EUR")!
    static let trackedCodes = ["USD", "CLP", "VES"]
    /// Fallback local (% de ejemplo / sin conexión) — unidades por 1 EUR.
    static let fallbackRates: [String: Double] = [
        "USD": 1.0720,
        "CLP": 1079.67,
        "VES": 1008.65
    ]

    private struct APIResponse: Decodable {
        let result: String?
        let rates: [String: Double]?
    }

    // MARK: - Live fetch

    func fetchLiveRates() async throws -> [String: Double] {
        var request = URLRequest(url: Self.endpoint)
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw FXError.invalidResponse
        }
        return try Self.parseRates(data: data)
    }

    static func parseRates(data: Data) throws -> [String: Double] {
        let decoded = try JSONDecoder().decode(APIResponse.self, from: data)
        if let result = decoded.result, result.lowercased() != "success" {
            throw FXError.invalidResponse
        }
        guard let all = decoded.rates else { throw FXError.invalidResponse }
        var picked: [String: Double] = [:]
        for code in trackedCodes {
            guard let value = all[code], value > 0 else { throw FXError.invalidResponse }
            picked[code] = value
        }
        return picked
    }

    // MARK: - Refresh + fallback

    @MainActor
    func refresh(context: ModelContext, existing: [CurrencyRate]) async -> FXRefreshResult {
        do {
            let fetched = try await fetchLiveRates()
            apply(rates: fetched, to: existing, context: context, forceFallback: false)
            try? context.save()
            return FXRefreshResult(
                rates: fetched,
                source: .live,
                message: "Tasas actualizadas en vivo",
                updatedAt: Date()
            )
        } catch {
            // Sin conexión o respuesta inválida: usar fallback local para las tasas que falten
            // y mantener las automáticas con el último valor local si ya existían.
            apply(rates: Self.fallbackRates, to: existing, context: context, forceFallback: true)
            try? context.save()
            return FXRefreshResult(
                rates: Self.fallbackRates,
                source: .fallback,
                message: "Sin conexión: usando tasas locales",
                updatedAt: Date()
            )
        }
    }

    @MainActor
    private func apply(rates: [String: Double], to existing: [CurrencyRate], context: ModelContext, forceFallback: Bool) {
        for code in Self.trackedCodes {
            guard let value = rates[code], value > 0 else { continue }
            if let stored = existing.first(where: { $0.code.uppercased() == code }) {
                // Respetar siempre el ajuste manual del usuario.
                guard !stored.isManual else { continue }
                if forceFallback {
                    // Si había una tasa local previa válida, no pisarla en cada intento fallido;
                    // solo rellenar si por algún motivo estuviera a 0.
                    if stored.rate <= 0 { stored.rate = value }
                } else {
                    stored.rate = value
                    stored.updatedAt = Date()
                }
            } else {
                let rate = CurrencyRate(
                    code: code,
                    rate: value,
                    isManual: false,
                    isVolatile: code == "VES",
                    updatedAt: Date()
                )
                context.insert(rate)
            }
        }
    }
}
