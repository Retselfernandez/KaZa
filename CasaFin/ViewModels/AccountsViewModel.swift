import Foundation
import SwiftData
import Observation
import SwiftUI

@MainActor
@Observable
final class AccountsViewModel {
    var selectedCountry = "Todos"
    var editingAccount: Account?
    var showEditor = false
    var showImportPreview = false
    var importFileName = ""
    var importDrafts: [CSVTransactionDraft] = []
    var adjustImportedBalance = true
    var importError: String?
    var selectedImportAccountID: UUID?
    var showExporter = false
    var exportDocument: CSVDocument?
    var exportFilename = "casafin_cuentas.csv"
    var alertMessage: String?
    var accountToDelete: Account?

    let countries = ["Todos", "ES", "CL", "VE", "US"]

    func filteredAccounts(_ accounts: [Account]) -> [Account] {
        accounts
            .filter { selectedCountry == "Todos" || $0.countryCode == selectedCountry }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    func startNewAccount() {
        editingAccount = nil
        showEditor = true
    }

    func startEdit(_ account: Account) {
        editingAccount = account
        showEditor = true
    }

    func delete(_ account: Account, context: ModelContext, transactions: [BankTransaction], positions: [BrokerPosition], orders: [BrokerOrder], snapshots: [PortfolioSnapshot]) {
        transactions.filter { $0.accountID == account.id }.forEach { context.delete($0) }
        positions.filter { $0.accountID == account.id }.forEach { context.delete($0) }
        orders.filter { $0.accountID == account.id }.forEach { context.delete($0) }
        snapshots.filter { $0.accountID == account.id }.forEach { context.delete($0) }
        context.delete(account)
        try? context.save()
    }

    // MARK: - Import

    func loadImportFile(url: URL, accounts: [Account], existingTransactions: [BankTransaction]) {
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard let text = CSVService.decodeText(data) else { throw CSVError.unreadable }
            let existingKeys = Set(existingTransactions.map { tx in
                CSVService.transactionKey(date: tx.date, concept: tx.concept, amount: tx.amount, note: tx.note, isFixed: tx.isFixed)
            })
            let drafts = try CSVService.parseTransactions(text: text, existingKeys: existingKeys)
            importFileName = url.lastPathComponent
            importDrafts = drafts
            adjustImportedBalance = true
            importError = nil
            let candidates = accounts.filter { !$0.isBroker }.sorted { $0.sortOrder < $1.sortOrder }
            selectedImportAccountID = selectedImportAccountID ?? candidates.first?.id
            showImportPreview = true
        } catch {
            importError = error.localizedDescription
            alertMessage = error.localizedDescription
        }
    }

    func confirmImport(accounts: [Account], context: ModelContext) -> Int {
        guard let account = accounts.first(where: { $0.id == selectedImportAccountID }) else { return 0 }
        let count = LedgerService.importTransactions(
            importDrafts,
            into: account,
            adjustBalance: adjustImportedBalance,
            context: context
        )
        importDrafts = []
        showImportPreview = false
        return count
    }

    // MARK: - Export

    func prepareAccountsExport(accounts: [Account], positions: [BrokerPosition], rates: [CurrencyRate]) {
        exportDocument = CSVDocument(text: CSVService.accountsCSV(accounts: accounts, positions: positions, rates: rates))
        exportFilename = "casafin_cuentas.csv"
        showExporter = true
    }

    func prepareTransactionsExport(transactions: [BankTransaction], accounts: [Account]) {
        var lines = ["Cuenta;Moneda;Fecha;Concepto;Importe;Categoria;Fijo;Nota"]
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "es_ES")
        formatter.dateFormat = "yyyy-MM-dd"
        let accountByID = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        for tx in transactions.sorted(by: { $0.date < $1.date }) {
            guard let account = accountByID[tx.accountID] else { continue }
            let fields: [String] = [
                account.name,
                account.currencyCode,
                formatter.string(from: tx.date),
                tx.concept,
                String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), tx.amount).replacingOccurrences(of: ".", with: ","),
                tx.category,
                tx.isFixed ? "1" : "0",
                tx.note
            ]
            lines.append(fields.map(escapeCSV).joined(separator: ";"))
        }
        exportDocument = CSVDocument(text: lines.joined(separator: "\n") + "\n")
        exportFilename = "casafin_movimientos.csv"
        showExporter = true
    }

    private func escapeCSV(_ value: String) -> String {
        if value.contains(";") || value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}

@MainActor
@Observable
final class BankAccountDetailViewModel {
    var selectedMonth = FinanceEngine.startOfMonth(Date())
    var showImportPreview = false
    var importFileName = ""
    var importDrafts: [CSVTransactionDraft] = []
    var adjustImportedBalance = true
    var importError: String?
    var exportDocument: CSVDocument?
    var exportFilename = "movimientos.csv"
    var showExporter = false
    var alertMessage: String?
    var transactionToDelete: BankTransaction?
    var didSelectInitialMonth = false

    func availableMonths(for accountID: UUID, transactions: [BankTransaction]) -> [Date] {
        let calendar = Calendar.current
        let months = Set(transactions.filter { $0.accountID == accountID }.map { FinanceEngine.startOfMonth($0.date, calendar: calendar) })
        let sorted = months.sorted(by: >)
        return sorted.isEmpty ? [FinanceEngine.startOfMonth(Date(), calendar: calendar)] : sorted
    }

    func selectLatestIfNeeded(accountID: UUID, transactions: [BankTransaction]) {
        guard !didSelectInitialMonth else { return }
        didSelectInitialMonth = true
        if let latest = availableMonths(for: accountID, transactions: transactions).first {
            selectedMonth = latest
        }
    }

    func transactions(in month: Date, accountID: UUID, all: [BankTransaction]) -> [BankTransaction] {
        let calendar = Calendar.current
        return all
            .filter { $0.accountID == accountID && calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }

    func income(for transactions: [BankTransaction]) -> Double {
        transactions.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount }
    }

    func expenses(for transactions: [BankTransaction]) -> Double {
        abs(transactions.filter { $0.amount < 0 }.reduce(0) { $0 + $1.amount })
    }

    func net(for transactions: [BankTransaction]) -> Double {
        transactions.reduce(0) { $0 + $1.amount }
    }

    func categoryBreakdown(for transactions: [BankTransaction]) -> [(category: String, amount: Double)] {
        var totals: [String: Double] = [:]
        for tx in transactions where tx.amount < 0 {
            totals[tx.category, default: 0] += abs(tx.amount)
        }
        return totals
            .map { (category: $0.key, amount: $0.value) }
            .sorted { $0.amount > $1.amount }
    }

    func loadImportFile(url: URL, accountID: UUID, existingTransactions: [BankTransaction]) {
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard let text = CSVService.decodeText(data) else { throw CSVError.unreadable }
            let existingKeys = Set(existingTransactions.filter { $0.accountID == accountID }.map { tx in
                CSVService.transactionKey(date: tx.date, concept: tx.concept, amount: tx.amount, note: tx.note, isFixed: tx.isFixed)
            })
            let drafts = try CSVService.parseTransactions(text: text, existingKeys: existingKeys)
            importFileName = url.lastPathComponent
            importDrafts = drafts
            adjustImportedBalance = true
            importError = nil
            showImportPreview = true
        } catch {
            importError = error.localizedDescription
            alertMessage = error.localizedDescription
        }
    }

    func confirmImport(account: Account, context: ModelContext) -> Int {
        let count = LedgerService.importTransactions(
            importDrafts,
            into: account,
            adjustBalance: adjustImportedBalance,
            context: context
        )
        importDrafts = []
        showImportPreview = false
        return count
    }

    func prepareExport(account: Account, transactions: [BankTransaction]) {
        let own = transactions.filter { $0.accountID == account.id }
        exportDocument = CSVDocument(text: CSVService.transactionsCSV(transactions: own, accountName: account.name, currency: account.currencyCode))
        let safeName = account.name.replacingOccurrences(of: " ", with: "_").lowercased()
        exportFilename = "casafin_\(safeName).csv"
        showExporter = true
    }

    func delete(_ transaction: BankTransaction, account: Account, context: ModelContext) {
        LedgerService.deleteTransaction(transaction, account: account, context: context)
    }
}
