import Foundation
import SwiftData

// MARK: - Enums

enum AccountType: String, CaseIterable, Identifiable {
    case checking
    case credit
    case broker
    case savings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .checking: return "Corriente"
        case .credit: return "Tarjeta/Crédito"
        case .broker: return "Broker/Inversión"
        case .savings: return "Ahorro"
        }
    }

    var icon: String {
        switch self {
        case .checking: return "building.columns.fill"
        case .credit: return "creditcard.fill"
        case .broker: return "chart.line.uptrend.xyaxis"
        case .savings: return "banknote.fill"
        }
    }
}

enum OrderSide: String, CaseIterable, Identifiable {
    case buy
    case sell

    var id: String { rawValue }
    var title: String { self == .buy ? "Compra" : "Venta" }
}

// MARK: - Member

@Model
final class Member {
    var id: UUID = UUID()
    var name: String = ""
    var monthlyIncome: Double = 0
    var sortOrder: Int = 0
    var colorHex: String = "1F6F5C"

    init(id: UUID = UUID(), name: String, monthlyIncome: Double, sortOrder: Int, colorHex: String) {
        self.id = id
        self.name = name
        self.monthlyIncome = monthlyIncome
        self.sortOrder = sortOrder
        self.colorHex = colorHex
    }
}

// MARK: - Savings Goal

@Model
final class SavingsGoal {
    var id: UUID = UUID()
    var name: String = "Meta de ahorro"
    var targetAmount: Double = 12000
    var currentAmount: Double = 0

    init(id: UUID = UUID(), name: String, targetAmount: Double, currentAmount: Double = 0) {
        self.id = id
        self.name = name
        self.targetAmount = targetAmount
        self.currentAmount = currentAmount
    }

    var progress: Double {
        guard targetAmount > 0 else { return 0 }
        return min(max(currentAmount / targetAmount, 0), 1)
    }

    var remaining: Double { max(targetAmount - currentAmount, 0) }
}

// MARK: - Currency Rate (unidades de moneda por 1 EUR)

@Model
final class CurrencyRate {
    var id: UUID = UUID()
    var code: String = "USD"
    var rate: Double = 1
    var isManual: Bool = false
    var isVolatile: Bool = false
    var updatedAt: Date = Date()

    init(id: UUID = UUID(), code: String, rate: Double, isManual: Bool = false, isVolatile: Bool = false, updatedAt: Date = Date()) {
        self.id = id
        self.code = code
        self.rate = rate
        self.isManual = isManual
        self.isVolatile = isVolatile
        self.updatedAt = updatedAt
    }

    var displayName: String {
        switch code.uppercased() {
        case "USD": return "Dólar estadounidense"
        case "CLP": return "Peso chileno"
        case "VES": return "Bolívar venezolano"
        default: return code.uppercased()
        }
    }
}

// MARK: - Account

@Model
final class Account {
    var id: UUID = UUID()
    var name: String = ""
    var countryCode: String = "ES"
    var typeRaw: String = AccountType.checking.rawValue
    var currencyCode: String = "EUR"
    var balance: Double = 0
    var cashBalance: Double = 0
    var sortOrder: Int = 0
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        name: String,
        countryCode: String,
        type: AccountType,
        currencyCode: String,
        balance: Double,
        cashBalance: Double = 0,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.countryCode = countryCode
        self.typeRaw = type.rawValue
        self.currencyCode = currencyCode
        self.balance = balance
        self.cashBalance = cashBalance
        self.sortOrder = sortOrder
        self.createdAt = Date()
    }

    var type: AccountType {
        get { AccountType(rawValue: typeRaw) ?? .checking }
        set { typeRaw = newValue.rawValue }
    }

    var isBroker: Bool { type == .broker }
}

// MARK: - Bank Transaction

@Model
final class BankTransaction {
    var id: UUID = UUID()
    var accountID: UUID = UUID()
    var date: Date = Date()
    var concept: String = ""
    /// Importe con signo en la moneda de la cuenta: positivo ingreso, negativo gasto.
    var amount: Double = 0
    var category: String = "Otros"
    var isFixed: Bool = false
    var note: String = ""

    init(
        id: UUID = UUID(),
        accountID: UUID,
        date: Date,
        concept: String,
        amount: Double,
        category: String = "Otros",
        isFixed: Bool = false,
        note: String = ""
    ) {
        self.id = id
        self.accountID = accountID
        self.date = date
        self.concept = concept
        self.amount = amount
        self.category = category
        self.isFixed = isFixed
        self.note = note
    }

    var isIncome: Bool { amount >= 0 }
}

// MARK: - Broker

@Model
final class BrokerPosition {
    var id: UUID = UUID()
    var accountID: UUID = UUID()
    var ticker: String = ""
    var companyName: String = ""
    var shares: Double = 0
    var averageCost: Double = 0
    var currentPrice: Double = 0
    var sortOrder: Int = 0

    init(
        id: UUID = UUID(),
        accountID: UUID,
        ticker: String,
        companyName: String = "",
        shares: Double,
        averageCost: Double,
        currentPrice: Double,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.accountID = accountID
        self.ticker = ticker
        self.companyName = companyName
        self.shares = shares
        self.averageCost = averageCost
        self.currentPrice = currentPrice
        self.sortOrder = sortOrder
    }

    var marketValue: Double { shares * currentPrice }
    var costBasis: Double { shares * averageCost }
    var gainLoss: Double { marketValue - costBasis }
    var gainLossPercent: Double { costBasis > 0 ? gainLoss / costBasis : 0 }
}

@Model
final class BrokerOrder {
    var id: UUID = UUID()
    var accountID: UUID = UUID()
    var date: Date = Date()
    var ticker: String = ""
    var sideRaw: String = OrderSide.buy.rawValue
    var quantity: Double = 0
    var price: Double = 0
    var status: String = "Ejecutada"

    init(
        id: UUID = UUID(),
        accountID: UUID,
        date: Date,
        ticker: String,
        side: OrderSide,
        quantity: Double,
        price: Double,
        status: String = "Ejecutada"
    ) {
        self.id = id
        self.accountID = accountID
        self.date = date
        self.ticker = ticker
        self.sideRaw = side.rawValue
        self.quantity = quantity
        self.price = price
        self.status = status
    }

    var side: OrderSide {
        get { OrderSide(rawValue: sideRaw) ?? .buy }
        set { sideRaw = newValue.rawValue }
    }

    var total: Double { quantity * price }
}

@Model
final class PortfolioSnapshot {
    var id: UUID = UUID()
    var accountID: UUID = UUID()
    var date: Date = Date()
    var value: Double = 0

    init(id: UUID = UUID(), accountID: UUID, date: Date, value: Double) {
        self.id = id
        self.accountID = accountID
        self.date = date
        self.value = value
    }
}

// MARK: - Expense item (Gastos tab)

@Model
final class ExpenseItem {
    var id: UUID = UUID()
    var name: String = ""
    var amount: Double = 0
    var currencyCode: String = "EUR"
    var isFixed: Bool = true
    var category: String = "Otros"
    var active: Bool = true
    var sortOrder: Int = 0

    init(
        id: UUID = UUID(),
        name: String,
        amount: Double,
        currencyCode: String = "EUR",
        isFixed: Bool = true,
        category: String = "Otros",
        active: Bool = true,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.currencyCode = currencyCode
        self.isFixed = isFixed
        self.category = category
        self.active = active
        self.sortOrder = sortOrder
    }
}

// MARK: - Purchase plan (Simulador)

@Model
final class PurchasePlan {
    var id: UUID = UUID()
    var item: String = ""
    var price: Double = 0
    var currencyCode: String = "EUR"
    var recipient: String = ""
    var months: Int = 1
    var startDate: Date = Date()
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        item: String,
        price: Double,
        currencyCode: String = "EUR",
        recipient: String,
        months: Int,
        startDate: Date = Date()
    ) {
        self.id = id
        self.item = item
        self.price = price
        self.currencyCode = currencyCode
        self.recipient = recipient
        self.months = max(months, 1)
        self.startDate = startDate
        self.createdAt = Date()
    }

    var monthlyPayment: Double {
        guard months > 0 else { return 0 }
        return price / Double(months)
    }
}
