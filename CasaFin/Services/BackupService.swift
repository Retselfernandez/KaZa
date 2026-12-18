import Foundation
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

// MARK: - DTOs

struct BackupPayload: Codable {
    var schemaVersion: Int
    var exportedAt: Date
    var members: [MemberDTO]
    var goals: [GoalDTO]
    var rates: [RateDTO]
    var accounts: [AccountDTO]
    var transactions: [TransactionDTO]
    var positions: [PositionDTO]
    var orders: [OrderDTO]
    var snapshots: [SnapshotDTO]
    var expenses: [ExpenseDTO]
    var purchasePlans: [PurchasePlanDTO]
}

struct MemberDTO: Codable {
    var id: UUID; var name: String; var monthlyIncome: Double; var sortOrder: Int; var colorHex: String
    init(_ m: Member) { id = m.id; name = m.name; monthlyIncome = m.monthlyIncome; sortOrder = m.sortOrder; colorHex = m.colorHex }
    func model() -> Member { Member(id: id, name: name, monthlyIncome: monthlyIncome, sortOrder: sortOrder, colorHex: colorHex) }
}

struct GoalDTO: Codable {
    var id: UUID; var name: String; var targetAmount: Double; var currentAmount: Double
    init(_ g: SavingsGoal) { id = g.id; name = g.name; targetAmount = g.targetAmount; currentAmount = g.currentAmount }
    func model() -> SavingsGoal { SavingsGoal(id: id, name: name, targetAmount: targetAmount, currentAmount: currentAmount) }
}

struct RateDTO: Codable {
    var id: UUID; var code: String; var rate: Double; var isManual: Bool; var isVolatile: Bool; var updatedAt: Date
    init(_ r: CurrencyRate) { id = r.id; code = r.code; rate = r.rate; isManual = r.isManual; isVolatile = r.isVolatile; updatedAt = r.updatedAt }
    func model() -> CurrencyRate { CurrencyRate(id: id, code: code, rate: rate, isManual: isManual, isVolatile: isVolatile, updatedAt: updatedAt) }
}

struct AccountDTO: Codable {
    var id: UUID; var name: String; var countryCode: String; var typeRaw: String; var currencyCode: String
    var balance: Double; var cashBalance: Double; var sortOrder: Int; var createdAt: Date
    init(_ a: Account) {
        id = a.id; name = a.name; countryCode = a.countryCode; typeRaw = a.typeRaw; currencyCode = a.currencyCode
        balance = a.balance; cashBalance = a.cashBalance; sortOrder = a.sortOrder; createdAt = a.createdAt
    }
    func model() -> Account {
        let account = Account(
            id: id,
            name: name,
            countryCode: countryCode,
            type: AccountType(rawValue: typeRaw) ?? .checking,
            currencyCode: currencyCode,
            balance: balance,
            cashBalance: cashBalance,
            sortOrder: sortOrder
        )
        account.createdAt = createdAt
        return account
    }
}

struct TransactionDTO: Codable {
    var id: UUID; var accountID: UUID; var date: Date; var concept: String; var amount: Double
    var category: String; var isFixed: Bool; var note: String
    init(_ t: BankTransaction) {
        id = t.id; accountID = t.accountID; date = t.date; concept = t.concept; amount = t.amount
        category = t.category; isFixed = t.isFixed; note = t.note
    }
    func model() -> BankTransaction {
        BankTransaction(id: id, accountID: accountID, date: date, concept: concept, amount: amount, category: category, isFixed: isFixed, note: note)
    }
}

struct PositionDTO: Codable {
    var id: UUID; var accountID: UUID; var ticker: String; var companyName: String; var shares: Double
    var averageCost: Double; var currentPrice: Double; var sortOrder: Int
    init(_ p: BrokerPosition) {
        id = p.id; accountID = p.accountID; ticker = p.ticker; companyName = p.companyName
        shares = p.shares; averageCost = p.averageCost; currentPrice = p.currentPrice; sortOrder = p.sortOrder
    }
    func model() -> BrokerPosition {
        BrokerPosition(id: id, accountID: accountID, ticker: ticker, companyName: companyName, shares: shares, averageCost: averageCost, currentPrice: currentPrice, sortOrder: sortOrder)
    }
}

struct OrderDTO: Codable {
    var id: UUID; var accountID: UUID; var date: Date; var ticker: String; var sideRaw: String
    var quantity: Double; var price: Double; var status: String
    init(_ o: BrokerOrder) {
        id = o.id; accountID = o.accountID; date = o.date; ticker = o.ticker; sideRaw = o.sideRaw
        quantity = o.quantity; price = o.price; status = o.status
    }
    func model() -> BrokerOrder {
        BrokerOrder(id: id, accountID: accountID, date: date, ticker: ticker, side: OrderSide(rawValue: sideRaw) ?? .buy, quantity: quantity, price: price, status: status)
    }
}

struct SnapshotDTO: Codable {
    var id: UUID; var accountID: UUID; var date: Date; var value: Double
    init(_ s: PortfolioSnapshot) { id = s.id; accountID = s.accountID; date = s.date; value = s.value }
    func model() -> PortfolioSnapshot { PortfolioSnapshot(id: id, accountID: accountID, date: date, value: value) }
}

struct ExpenseDTO: Codable {
    var id: UUID; var name: String; var amount: Double; var currencyCode: String; var isFixed: Bool
    var category: String; var active: Bool; var sortOrder: Int
    init(_ e: ExpenseItem) {
        id = e.id; name = e.name; amount = e.amount; currencyCode = e.currencyCode; isFixed = e.isFixed
        category = e.category; active = e.active; sortOrder = e.sortOrder
    }
    func model() -> ExpenseItem {
        ExpenseItem(id: id, name: name, amount: amount, currencyCode: currencyCode, isFixed: isFixed, category: category, active: active, sortOrder: sortOrder)
    }
}

struct PurchasePlanDTO: Codable {
    var id: UUID; var item: String; var price: Double; var currencyCode: String; var recipient: String
    var months: Int; var startDate: Date; var createdAt: Date
    init(_ p: PurchasePlan) {
        id = p.id; item = p.item; price = p.price; currencyCode = p.currencyCode; recipient = p.recipient
        months = p.months; startDate = p.startDate; createdAt = p.createdAt
    }
    func model() -> PurchasePlan {
        let plan = PurchasePlan(id: id, item: item, price: price, currencyCode: currencyCode, recipient: recipient, months: months, startDate: startDate)
        plan.createdAt = createdAt
        return plan
    }
}

// MARK: - Documento exportable

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw BackupError.unreadable }
        self.text = String(data: data, encoding: .utf8) ?? ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

// MARK: - Servicio

enum BackupError: LocalizedError {
    case unreadable
    case invalidFormat
    case unsupportedVersion(Int)
    case noMembers

    var errorDescription: String? {
        switch self {
        case .unreadable: return "No se ha podido leer el archivo de copia de seguridad."
        case .invalidFormat: return "El archivo no es una copia de seguridad válida de KaZa."
        case .unsupportedVersion(let version): return "La copia usa una versión no soportada (\(version))."
        case .noMembers: return "La copia no contiene ningún miembro del hogar."
        }
    }
}

struct BackupSummary {
    let accounts: Int
    let transactions: Int
    let positions: Int
    let orders: Int
    let expenses: Int
    let purchasePlans: Int
    let members: Int

    var message: String {
        "\(members) miembro\(members == 1 ? "" : "s") · \(accounts) cuenta\(accounts == 1 ? "" : "s") · \(transactions) movimiento\(transactions == 1 ? "" : "s") · \(positions) posición\(positions == 1 ? "" : "es") · \(orders) orden\(orders == 1 ? "" : "es") · \(expenses) gasto\(expenses == 1 ? "" : "s") · \(purchasePlans) compra\(purchasePlans == 1 ? "" : "s")"
    }
}

@MainActor
enum BackupService {
    static let currentVersion = 1

    static func makePayload(context: ModelContext) throws -> BackupPayload {
        let members = try context.fetch(FetchDescriptor<Member>())
        let goals = try context.fetch(FetchDescriptor<SavingsGoal>())
        let rates = try context.fetch(FetchDescriptor<CurrencyRate>())
        let accounts = try context.fetch(FetchDescriptor<Account>())
        let transactions = try context.fetch(FetchDescriptor<BankTransaction>())
        let positions = try context.fetch(FetchDescriptor<BrokerPosition>())
        let orders = try context.fetch(FetchDescriptor<BrokerOrder>())
        let snapshots = try context.fetch(FetchDescriptor<PortfolioSnapshot>())
        let expenses = try context.fetch(FetchDescriptor<ExpenseItem>())
        let plans = try context.fetch(FetchDescriptor<PurchasePlan>())

        return BackupPayload(
            schemaVersion: currentVersion,
            exportedAt: Date(),
            members: members.map(MemberDTO.init),
            goals: goals.map(GoalDTO.init),
            rates: rates.map(RateDTO.init),
            accounts: accounts.map(AccountDTO.init),
            transactions: transactions.map(TransactionDTO.init),
            positions: positions.map(PositionDTO.init),
            orders: orders.map(OrderDTO.init),
            snapshots: snapshots.map(SnapshotDTO.init),
            expenses: expenses.map(ExpenseDTO.init),
            purchasePlans: plans.map(PurchasePlanDTO.init)
        )
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    static func makeBackup(context: ModelContext) throws -> (document: BackupDocument, filename: String) {
        let payload = try makePayload(context: context)
        let data = try encoder().encode(payload)
        guard let text = String(data: data, encoding: .utf8) else { throw BackupError.unreadable }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let filename = "KaZa-backup-\(formatter.string(from: Date())).json"
        return (BackupDocument(text: text), filename)
    }

    static func decode(data: Data) throws -> (payload: BackupPayload, summary: BackupSummary) {
        let payload: BackupPayload
        do {
            payload = try decoder().decode(BackupPayload.self, from: data)
        } catch {
            throw BackupError.invalidFormat
        }
        guard payload.schemaVersion == currentVersion else { throw BackupError.unsupportedVersion(payload.schemaVersion) }
        guard !payload.members.isEmpty else { throw BackupError.noMembers }
        let summary = BackupSummary(
            accounts: payload.accounts.count,
            transactions: payload.transactions.count,
            positions: payload.positions.count,
            orders: payload.orders.count,
            expenses: payload.expenses.count,
            purchasePlans: payload.purchasePlans.count,
            members: payload.members.count
        )
        return (payload, summary)
    }

    static func restore(payload: BackupPayload, context: ModelContext) {
        AppDataService.deleteAll(context: context)
        payload.members.forEach { context.insert($0.model()) }
        payload.goals.forEach { context.insert($0.model()) }
        payload.rates.forEach { context.insert($0.model()) }
        AppDataService.ensureDefaultRates(context: context)
        payload.accounts.forEach { context.insert($0.model()) }
        payload.transactions.forEach { context.insert($0.model()) }
        payload.positions.forEach { context.insert($0.model()) }
        payload.orders.forEach { context.insert($0.model()) }
        payload.snapshots.forEach { context.insert($0.model()) }
        payload.expenses.forEach { context.insert($0.model()) }
        payload.purchasePlans.forEach { context.insert($0.model()) }
        try? context.save()
    }
}
