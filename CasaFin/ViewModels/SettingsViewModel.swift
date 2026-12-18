import Foundation
import SwiftData
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    var isRefreshingRates = false
    var refreshMessage: String?
    var lastSource: FXSource?

    // Copias de seguridad y datos
    var showExporter = false
    var backupDocument: BackupDocument?
    var backupFilename = "KaZa-backup.json"
    var showImporter = false
    var pendingBackup: BackupPayload?
    var pendingBackupSummary: String?
    var showRestoreConfirmation = false
    var showDemoConfirmation = false
    var showDeleteAllConfirmation = false
    var alertMessage: String?

    @ObservationIgnored private let fxService = FXRateService()

    func sortedRates(_ rates: [CurrencyRate]) -> [CurrencyRate] {
        let order = ["USD", "CLP", "VES"]
        return rates.sorted { lhs, rhs in
            let left = order.firstIndex(of: lhs.code.uppercased()) ?? 99
            let right = order.firstIndex(of: rhs.code.uppercased()) ?? 99
            return left < right
        }
    }

    func refreshRates(context: ModelContext, rates: [CurrencyRate]) async {
        guard !isRefreshingRates else { return }
        isRefreshingRates = true
        let result = await fxService.refresh(context: context, existing: rates)
        lastSource = result.source
        refreshMessage = result.message
        isRefreshingRates = false
    }

    // MARK: - Backup

    func prepareBackup(context: ModelContext) {
        do {
            let backup = try BackupService.makeBackup(context: context)
            backupDocument = backup.document
            backupFilename = backup.filename
            showExporter = true
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    func loadBackupFile(url: URL) {
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let result = try BackupService.decode(data: data)
            pendingBackup = result.payload
            pendingBackupSummary = result.summary.message
            showRestoreConfirmation = true
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    func restorePendingBackup(context: ModelContext) {
        guard let payload = pendingBackup else { return }
        BackupService.restore(payload: payload, context: context)
        pendingBackup = nil
        pendingBackupSummary = nil
        alertMessage = "Copia de seguridad restaurada correctamente."
    }

    // MARK: - Demo / borrado

    func loadDemo(context: ModelContext) {
        AppDataService.loadDemo(context: context)
        alertMessage = "Datos de demostración cargados."
    }

    func deleteAllData(context: ModelContext) {
        AppDataService.deleteAll(context: context)
    }
}
