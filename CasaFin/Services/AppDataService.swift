import Foundation
import SwiftData

/// Servicio de arranque, datos de demostración ficticios y borrado completo.
/// La app pública NO carga datos personales: arranca vacía y muestra el onboarding.
@MainActor
enum AppDataService {

    // MARK: - Tasas por defecto

    static func ensureDefaultRates(context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<CurrencyRate>())) ?? []
        for code in FXRateService.trackedCodes where !existing.contains(where: { $0.code.uppercased() == code }) {
            context.insert(CurrencyRate(
                code: code,
                rate: FXRateService.fallbackRates[code] ?? 1,
                isManual: false,
                isVolatile: code == "VES",
                updatedAt: Date()
            ))
        }
    }

    // MARK: - Onboarding

    static func createHousehold(
        memberAName: String,
        memberAIncome: Double,
        memberBName: String?,
        memberBIncome: Double?,
        goalName: String?,
        goalTarget: Double?,
        goalCurrent: Double?,
        context: ModelContext
    ) {
        ensureDefaultRates(context: context)

        let a = Member(
            name: memberAName.trimmingCharacters(in: .whitespacesAndNewlines),
            monthlyIncome: max(memberAIncome, 0),
            sortOrder: 0,
            colorHex: "1F6F5C"
        )
        context.insert(a)

        let cleanB = memberBName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !cleanB.isEmpty {
            let b = Member(
                name: cleanB,
                monthlyIncome: max(memberBIncome ?? 0, 0),
                sortOrder: 1,
                colorHex: "2F7DD1"
            )
            context.insert(b)
        }

        if let target = goalTarget, target > 0 {
            let cleanName = goalName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            context.insert(SavingsGoal(
                name: cleanName.isEmpty ? "Meta de ahorro" : cleanName,
                targetAmount: target,
                currentAmount: max(goalCurrent ?? 0, 0)
            ))
        }
        try? context.save()
    }

    // MARK: - Borrado total

    static func deleteAll(context: ModelContext) {
        deleteAll(Member.self, context: context)
        deleteAll(SavingsGoal.self, context: context)
        deleteAll(CurrencyRate.self, context: context)
        deleteAll(Account.self, context: context)
        deleteAll(BankTransaction.self, context: context)
        deleteAll(BrokerPosition.self, context: context)
        deleteAll(BrokerOrder.self, context: context)
        deleteAll(PortfolioSnapshot.self, context: context)
        deleteAll(ExpenseItem.self, context: context)
        deleteAll(PurchasePlan.self, context: context)
        try? context.save()
    }

    private static func deleteAll<T: PersistentModel>(_ type: T.Type, context: ModelContext) {
        let items = (try? context.fetch(FetchDescriptor<T>())) ?? []
        items.forEach { context.delete($0) }
    }

    // MARK: - Datos de demostración (ficticios y relativos a hoy)

    static func loadDemo(context: ModelContext) {
        deleteAll(context: context)

        // Miembros ficticios
        let alex = Member(name: "Alex", monthlyIncome: 2400, sortOrder: 0, colorHex: "1F6F5C")
        let sam = Member(name: "Sam", monthlyIncome: 1800, sortOrder: 1, colorHex: "2F7DD1")
        context.insert(alex)
        context.insert(sam)

        // Meta
        context.insert(SavingsGoal(name: "Fondo de emergencia", targetAmount: 10000, currentAmount: 2500))

        // Tasas fallback locales
        for code in FXRateService.trackedCodes {
            context.insert(CurrencyRate(
                code: code,
                rate: FXRateService.fallbackRates[code] ?? 1,
                isManual: false,
                isVolatile: code == "VES",
                updatedAt: Date()
            ))
        }

        // Cuentas
        let norde = Account(name: "Cuenta Nórdica", countryCode: "ES", type: .checking, currencyCode: "EUR", balance: 3250, sortOrder: 0)
        let andes = Account(name: "Andes Bank", countryCode: "CL", type: .checking, currencyCode: "CLP", balance: 620000, sortOrder: 1)
        let prestamo = Account(name: "Préstamo Andes", countryCode: "CL", type: .credit, currencyCode: "CLP", balance: -1250000, sortOrder: 2)
        let orinoco = Account(name: "Banco Orinoco", countryCode: "VE", type: .checking, currencyCode: "VES", balance: 42500, sortOrder: 3)
        let broker = Account(name: "Broker Global", countryCode: "US", type: .broker, currencyCode: "USD", balance: 0, cashBalance: 500, sortOrder: 4)
        [norde, andes, prestamo, orinoco, broker].forEach { context.insert($0) }

        // Movimientos de los últimos 3 meses (mes actual y dos anteriores)
        for offset in [-2, -1, 0] {
            insertTx(accountID: norde.id, offset: offset, day: 1, concept: "Nómina Alex", amount: 2400, category: "Ingresos", isFixed: false, context: context)
            insertTx(accountID: norde.id, offset: offset, day: 1, concept: "Nómina Sam", amount: 1800, category: "Ingresos", isFixed: false, context: context)
            insertTx(accountID: norde.id, offset: offset, day: 3, concept: "Alquiler", amount: -820, category: "Vivienda", isFixed: true, context: context)
            insertTx(accountID: norde.id, offset: offset, day: 5, concept: "Supermercado", amount: -450, category: "Alimentación", isFixed: true, context: context)
            insertTx(accountID: norde.id, offset: offset, day: 7, concept: "Internet", amount: -35, category: "Suministros", isFixed: true, context: context)
            insertTx(accountID: norde.id, offset: offset, day: 12, concept: "Transporte", amount: -65, category: "Transporte", isFixed: false, context: context)
            insertTx(accountID: norde.id, offset: offset, day: 15, concept: "Ocio", amount: -90, category: "Ocio", isFixed: false, context: context)

            insertTx(accountID: andes.id, offset: offset, day: 5, concept: "Gastos comunes", amount: -120000, category: "Vivienda", isFixed: true, context: context)
            insertTx(accountID: prestamo.id, offset: offset, day: 10, concept: "Cuota préstamo", amount: -95000, category: "Deudas", isFixed: true, context: context)
            insertTx(accountID: orinoco.id, offset: offset, day: 8, concept: "Internet móvil", amount: -28000, category: "Suministros", isFixed: true, context: context)
        }

        // Posiciones del broker
        let positions: [(String, String, Double, Double, Double)] = [
            ("VOO", "Vanguard S&P 500 ETF", 4, 380, 460),
            ("AAPL", "Apple Inc.", 5, 170, 195),
            ("MSFT", "Microsoft Corp.", 2, 350, 410)
        ]
        for (index, item) in positions.enumerated() {
            context.insert(BrokerPosition(
                accountID: broker.id,
                ticker: item.0,
                companyName: item.1,
                shares: item.2,
                averageCost: item.3,
                currentPrice: item.4,
                sortOrder: index
            ))
        }
        let brokerTotal = FinanceEngine.brokerTotalValue(
            positions: positions.map { item in
                BrokerPosition(accountID: broker.id, ticker: item.0, shares: item.2, averageCost: item.3, currentPrice: item.4)
            },
            cash: broker.cashBalance
        )
        broker.balance = brokerTotal // 3.635 USD en posiciones + 500 USD efectivo = 4.135 USD

        // Órdenes de ejemplo (relativas a hoy)
        let orders: [(offset: Int, day: Int, ticker: String, side: OrderSide, qty: Double, price: Double, status: String)] = [
            (-4, 15, "VOO", .buy, 4, 380, "Ejecutada"),
            (-3, 12, "AAPL", .buy, 5, 170, "Ejecutada"),
            (-2, 9, "MSFT", .buy, 2, 350, "Ejecutada"),
            (0, 15, "VOO", .buy, 1, 495, "Pendiente")
        ]
        for order in orders {
            context.insert(BrokerOrder(
                accountID: broker.id,
                date: date(offset: order.offset, day: order.day),
                ticker: order.ticker,
                side: order.side,
                quantity: order.qty,
                price: order.price,
                status: order.status
            ))
        }

        // Histórico de rendimiento de 6 meses (termina en el valor actual)
        let history: [Double] = [3320, 3480, 3650, 3820, 3980, brokerTotal]
        for (index, value) in history.enumerated() {
            let offset = index - (history.count - 1)
            context.insert(PortfolioSnapshot(
                accountID: broker.id,
                date: date(offset: offset, day: 1),
                value: value
            ))
        }

        // Gastos recurrentes (planificación)
        let expenses: [(String, Double, String, Bool, String)] = [
            ("Alquiler", 820, "EUR", true, "Vivienda"),
            ("Supermercado", 450, "EUR", true, "Alimentación"),
            ("Internet", 35, "EUR", true, "Suministros"),
            ("Gastos comunes", 120000, "CLP", true, "Vivienda"),
            ("Cuota préstamo", 95000, "CLP", true, "Deudas"),
            ("Internet móvil", 28000, "VES", true, "Suministros"),
            ("Transporte", 65, "EUR", false, "Transporte"),
            ("Ocio", 90, "EUR", false, "Ocio")
        ]
        for (index, item) in expenses.enumerated() {
            context.insert(ExpenseItem(
                name: item.0,
                amount: item.1,
                currencyCode: item.2,
                isFixed: item.3,
                category: item.4,
                active: true,
                sortOrder: index
            ))
        }

        // Compras a futuro de ejemplo
        let monthStart = FinanceEngine.startOfMonth(Date())
        context.insert(PurchasePlan(item: "Portátil", price: 1200, currencyCode: "EUR", recipient: "Alex", months: 6, startDate: monthStart))
        context.insert(PurchasePlan(item: "Bicicleta", price: 600, currencyCode: "EUR", recipient: "Sam", months: 4, startDate: monthStart))

        try? context.save()
    }

    // MARK: - Helpers de fechas

    private static func date(offset: Int, day: Int, calendar: Calendar = .current) -> Date {
        let base = FinanceEngine.addMonths(offset, to: Date(), calendar: calendar)
        var comps = calendar.dateComponents([.year, .month], from: base)
        let maxDay = calendar.range(of: .day, in: .month, for: base)?.count ?? 28
        comps.day = min(max(day, 1), maxDay)
        comps.hour = 12
        return calendar.date(from: comps) ?? base
    }

    private static func insertTx(
        accountID: UUID,
        offset: Int,
        day: Int,
        concept: String,
        amount: Double,
        category: String,
        isFixed: Bool,
        context: ModelContext
    ) {
        context.insert(BankTransaction(
            accountID: accountID,
            date: date(offset: offset, day: day),
            concept: concept,
            amount: amount,
            category: category,
            isFixed: isFixed
        ))
    }
}
