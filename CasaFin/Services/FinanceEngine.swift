import Foundation
import SwiftData

struct MonthFlow: Identifiable {
    let id = UUID()
    let month: Date
    let incomeEUR: Double
    let expenseEUR: Double

    var netEUR: Double { incomeEUR - expenseEUR }
    var label: String { month.monthShortTitle }
}

struct MonthlyProjection: Identifiable {
    let id = UUID()
    let month: Date
    let purchaseTotalEUR: Double
    let netFlowEUR: Double
    let cumulativeEUR: Double

    var shortLabel: String { month.monthShort }
    var title: String { month.monthShortTitle }
}

enum FinanceEngine {
    // MARK: - Currency

    static func normalizedCurrency(_ currency: String) -> String {
        let value = currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        switch value {
        case "EUROS", "€", "": return "EUR"
        default: return value
        }
    }

    static func rate(for currencyCode: String, rates: [CurrencyRate]) -> Double {
        let code = normalizedCurrency(currencyCode)
        if code == "EUR" { return 1 }
        if let stored = rates.first(where: { $0.code.uppercased() == code }), stored.rate > 0 {
            return stored.rate
        }
        return FXRateService.fallbackRates[code] ?? 1
    }

    /// Convierte entre dos monedas usando EUR como base.
    static func convert(_ amount: Double, from: String, to: String, rates: [CurrencyRate]) -> Double {
        let fromCode = normalizedCurrency(from)
        let toCode = normalizedCurrency(to)
        if fromCode == toCode { return amount }
        let rateFrom = rate(for: fromCode, rates: rates)
        let rateTo = rate(for: toCode, rates: rates)
        let amountEUR = fromCode == "EUR" ? amount : amount / rateFrom
        return toCode == "EUR" ? amountEUR : amountEUR * rateTo
    }

    static func convertToEUR(_ amount: Double, currency: String, rates: [CurrencyRate]) -> Double {
        convert(amount, from: currency, to: "EUR", rates: rates)
    }

    // MARK: - Members / split

    static func salarySplit(members: [Member]) -> (a: Double, b: Double) {
        let sorted = members.sorted { $0.sortOrder < $1.sortOrder }
        guard let first = sorted.first else { return (0.5, 0.5) }
        if sorted.count == 1 {
            return (1.0, 0.0)
        }
        let incomeA = max(first.monthlyIncome, 0)
        let incomeB = max(sorted.dropFirst().first?.monthlyIncome ?? 0, 0)
        let total = incomeA + incomeB
        guard total > 0 else { return (0.5, 0.5) }
        return (incomeA / total, incomeB / total)
    }

    static func totalMonthlyIncome(members: [Member]) -> Double {
        members.reduce(0) { $0 + max($1.monthlyIncome, 0) }
    }

    // MARK: - Broker

    static func brokerPositionsValue(positions: [BrokerPosition]) -> Double {
        positions.reduce(0) { $0 + $1.shares * $1.currentPrice }
    }

    static func brokerCostBasis(positions: [BrokerPosition]) -> Double {
        positions.reduce(0) { $0 + $1.shares * $1.averageCost }
    }

    static func brokerTotalValue(positions: [BrokerPosition], cash: Double) -> Double {
        brokerPositionsValue(positions: positions) + max(cash, 0)
    }

    /// Valor nativo de una cuenta. Para el broker se calcula con posiciones + efectivo.
    static func accountNativeValue(_ account: Account, positions: [BrokerPosition]) -> Double {
        if account.isBroker {
            let own = positions.filter { $0.accountID == account.id }
            return brokerTotalValue(positions: own, cash: account.cashBalance)
        }
        return account.balance
    }

    static func accountValueEUR(_ account: Account, positions: [BrokerPosition], rates: [CurrencyRate]) -> Double {
        let native = accountNativeValue(account, positions: positions)
        return convertToEUR(native, currency: account.currencyCode, rates: rates)
    }

    static func consolidatedBalanceEUR(accounts: [Account], positions: [BrokerPosition], rates: [CurrencyRate]) -> Double {
        accounts.reduce(0) { $0 + accountValueEUR($1, positions: positions, rates: rates) }
    }

    static func totalAssetsEUR(accounts: [Account], positions: [BrokerPosition], rates: [CurrencyRate]) -> Double {
        accounts.reduce(0) { partial, account in
            let value = accountValueEUR(account, positions: positions, rates: rates)
            return partial + max(value, 0)
        }
    }

    static func totalLiabilitiesEUR(accounts: [Account], positions: [BrokerPosition], rates: [CurrencyRate]) -> Double {
        accounts.reduce(0) { partial, account in
            let value = accountValueEUR(account, positions: positions, rates: rates)
            return partial + min(value, 0)
        }
    }

    /// Suma automáticamente al saldo del broker = posiciones + efectivo y actualiza el snapshot del mes actual.
    @discardableResult
    static func recalculateBroker(
        account: Account,
        positions: [BrokerPosition],
        snapshots: [PortfolioSnapshot],
        context: ModelContext,
        referenceDate: Date = Date()
    ) -> Double {
        let ownPositions = positions.filter { $0.accountID == account.id }
        let total = brokerTotalValue(positions: ownPositions, cash: account.cashBalance)
        account.balance = total

        let ownSnapshots = snapshots.filter { $0.accountID == account.id }
        let calendar = Calendar.current
        if let current = ownSnapshots.first(where: { calendar.isDate($0.date, equalTo: referenceDate, toGranularity: .month) }) {
            current.value = total
        } else if let latest = ownSnapshots.sorted(by: { $0.date < $1.date }).last,
                  latest.date > referenceDate {
            latest.value = total
        } else {
            let monthStart = startOfMonth(referenceDate, calendar: calendar)
            context.insert(PortfolioSnapshot(accountID: account.id, date: monthStart, value: total))
        }
        return total
    }

    // MARK: - Expenses / base cash flow

    static func expensesTotalEUR(expenses: [ExpenseItem], isFixed: Bool? = nil, rates: [CurrencyRate]) -> Double {
        expenses
            .filter { $0.active && (isFixed == nil || $0.isFixed == isFixed) }
            .reduce(0) { $0 + convertToEUR($1.amount, currency: $1.currencyCode, rates: rates) }
    }

    static func baseMonthlyNetEUR(members: [Member], expenses: [ExpenseItem], rates: [CurrencyRate]) -> Double {
        totalMonthlyIncome(members: members) - expensesTotalEUR(expenses: expenses, rates: rates)
    }

    // MARK: - Purchases / projections

    static func purchaseAmount(_ plan: PurchasePlan, in month: Date, calendar: Calendar = .current) -> Double {
        let start = startOfMonth(plan.startDate, calendar: calendar)
        let target = startOfMonth(month, calendar: calendar)
        let diff = calendar.dateComponents([.month], from: start, to: target).month ?? -1
        guard diff >= 0 && diff < plan.months else { return 0 }
        return plan.monthlyPayment
    }

    static func planMonthlyEUR(_ plan: PurchasePlan, rates: [CurrencyRate]) -> Double {
        convertToEUR(plan.monthlyPayment, currency: plan.currencyCode, rates: rates)
    }

    static func projection(
        plans: [PurchasePlan],
        baseMonthlyNetEUR: Double,
        rates: [CurrencyRate],
        months: Int = 12,
        from startDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [MonthlyProjection] {
        var result: [MonthlyProjection] = []
        var cumulative = 0.0
        for offset in 0..<max(months, 0) {
            let month = addMonths(offset, to: startDate, calendar: calendar)
            let purchases = plans.reduce(0) { partial, plan in
                let native = purchaseAmount(plan, in: month, calendar: calendar)
                return partial + convertToEUR(native, currency: plan.currencyCode, rates: rates)
            }
            let net = baseMonthlyNetEUR - purchases
            cumulative += net
            result.append(MonthlyProjection(
                month: month,
                purchaseTotalEUR: purchases,
                netFlowEUR: net,
                cumulativeEUR: cumulative
            ))
        }
        return result
    }

    // MARK: - Monthly flows

    static func monthlyFlows(
        transactions: [BankTransaction],
        accounts: [Account],
        rates: [CurrencyRate],
        maxMonths: Int = 6,
        calendar: Calendar = .current
    ) -> [MonthFlow] {
        let accountByID = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        struct Bucket {
            var income: Double = 0
            var expense: Double = 0
        }
        var buckets: [Date: Bucket] = [:]

        for tx in transactions {
            guard let account = accountByID[tx.accountID] else { continue }
            let key = startOfMonth(tx.date, calendar: calendar)
            let eur = convertToEUR(tx.amount, currency: account.currencyCode, rates: rates)
            if tx.amount >= 0 {
                buckets[key, default: Bucket()].income += eur
            } else {
                buckets[key, default: Bucket()].expense += abs(eur)
            }
        }

        let sorted = buckets.keys.sorted()
        let selected = sorted.suffix(max(maxMonths, 0))
        return selected.map { month in
            let bucket = buckets[month] ?? Bucket()
            return MonthFlow(month: month, incomeEUR: bucket.income, expenseEUR: bucket.expense)
        }
    }

    // MARK: - Dates

    static func startOfMonth(_ date: Date, calendar: Calendar = .current) -> Date {
        let comps = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: comps) ?? date
    }

    static func addMonths(_ offset: Int, to date: Date, calendar: Calendar = .current) -> Date {
        let base = startOfMonth(date, calendar: calendar)
        return calendar.date(byAdding: .month, value: offset, to: base) ?? date
    }

    static func makeDate(year: Int, month: Int, day: Int, calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date()
    }
}
