import XCTest
import SwiftData
import UIKit
@testable import CasaFin

@MainActor
final class CasaFinTests: XCTestCase {

    private func makeContext() throws -> ModelContext {
        let schema = Schema([
            Member.self,
            SavingsGoal.self,
            CurrencyRate.self,
            Account.self,
            BankTransaction.self,
            BrokerPosition.self,
            BrokerOrder.self,
            PortfolioSnapshot.self,
            ExpenseItem.self,
            PurchasePlan.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        return ModelContext(container)
    }

    // MARK: - Demo / onboarding

    func testDemoDataIsCompleteAndFictional() throws {
        let context = try makeContext()
        AppDataService.loadDemo(context: context)

        let members = try context.fetch(FetchDescriptor<Member>()).sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(members.count, 2)
        XCTAssertEqual(members[0].name, "Alex")
        XCTAssertEqual(members[0].monthlyIncome, 2400, accuracy: 0.001)
        XCTAssertEqual(members[1].name, "Sam")
        XCTAssertEqual(members[1].monthlyIncome, 1800, accuracy: 0.001)

        let goals = try context.fetch(FetchDescriptor<SavingsGoal>())
        XCTAssertEqual(goals.count, 1)
        XCTAssertEqual(goals[0].name, "Fondo de emergencia")
        XCTAssertEqual(goals[0].targetAmount, 10000, accuracy: 0.001)
        XCTAssertEqual(goals[0].currentAmount, 2500, accuracy: 0.001)

        let rates = try context.fetch(FetchDescriptor<CurrencyRate>())
        XCTAssertEqual(rates.count, 3)
        let byCode = Dictionary(uniqueKeysWithValues: rates.map { ($0.code, $0) })
        XCTAssertEqual(byCode["USD"]?.rate ?? 0, 1.0720, accuracy: 0.0001)
        XCTAssertEqual(byCode["CLP"]?.rate ?? 0, 1079.67, accuracy: 0.0001)
        XCTAssertEqual(byCode["VES"]?.rate ?? 0, 1008.65, accuracy: 0.0001)
        XCTAssertEqual(byCode["VES"]?.isVolatile, true)

        let accounts = try context.fetch(FetchDescriptor<Account>()).sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(accounts.count, 5)
        XCTAssertEqual(accounts[0].name, "Cuenta Nórdica")
        XCTAssertEqual(accounts[0].balance, 3250, accuracy: 0.001)
        XCTAssertEqual(accounts[1].name, "Andes Bank")
        XCTAssertEqual(accounts[1].balance, 620000, accuracy: 0.001)
        XCTAssertEqual(accounts[2].name, "Préstamo Andes")
        XCTAssertEqual(accounts[2].balance, -1250000, accuracy: 0.001)
        XCTAssertEqual(accounts[3].name, "Banco Orinoco")
        XCTAssertEqual(accounts[3].balance, 42500, accuracy: 0.001)
        let broker = accounts[4]
        XCTAssertEqual(broker.name, "Broker Global")
        XCTAssertEqual(broker.cashBalance, 500, accuracy: 0.001)

        let positions = try context.fetch(FetchDescriptor<BrokerPosition>()).filter { $0.accountID == broker.id }
        XCTAssertEqual(positions.count, 3)
        // 4*460 + 5*195 + 2*410 + 500 = 4.135 USD
        XCTAssertEqual(FinanceEngine.brokerTotalValue(positions: positions, cash: broker.cashBalance), 4135, accuracy: 0.001)
        XCTAssertEqual(broker.balance, 4135, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.accountNativeValue(broker, positions: positions), 4135, accuracy: 0.001)

        let transactions = try context.fetch(FetchDescriptor<BankTransaction>())
        XCTAssertEqual(transactions.count, 30)
        XCTAssertTrue(transactions.contains { $0.concept == "Alquiler" && abs($0.amount + 820) < 0.001 })
        XCTAssertTrue(transactions.contains { $0.concept == "Gastos comunes" && abs($0.amount + 120000) < 0.001 })
        XCTAssertTrue(transactions.contains { $0.concept == "Internet móvil" && abs($0.amount + 28000) < 0.001 })

        let orders = try context.fetch(FetchDescriptor<BrokerOrder>())
        XCTAssertEqual(orders.count, 4)
        let snapshots = try context.fetch(FetchDescriptor<PortfolioSnapshot>())
        XCTAssertEqual(snapshots.count, 6)
        XCTAssertEqual(snapshots.sorted { $0.date < $1.date }.last?.value ?? 0, 4135, accuracy: 0.001)

        let expenses = try context.fetch(FetchDescriptor<ExpenseItem>())
        XCTAssertEqual(expenses.count, 8)

        let plans = try context.fetch(FetchDescriptor<PurchasePlan>())
        XCTAssertEqual(plans.count, 2)
        XCTAssertTrue(plans.contains { $0.item == "Portátil" && $0.months == 6 && $0.price == 1200 })
        XCTAssertTrue(plans.contains { $0.item == "Bicicleta" && $0.months == 4 && $0.price == 600 })
    }

    func testOnboardingCreateHouseholdAndDeleteAll() throws {
        let context = try makeContext()
        AppDataService.loadDemo(context: context)
        AppDataService.deleteAll(context: context)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Member>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Account>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<BankTransaction>()), 0)

        AppDataService.createHousehold(
            memberAName: "Alex",
            memberAIncome: 2400,
            memberBName: "Sam",
            memberBIncome: 1800,
            goalName: "Fondo",
            goalTarget: 10000,
            goalCurrent: 2500,
            context: context
        )

        let members = try context.fetch(FetchDescriptor<Member>()).sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(members.map(\.name), ["Alex", "Sam"])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SavingsGoal>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<CurrencyRate>()), 3)
        // Un hogar nuevo no arrastra cuentas ni movimientos personales
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Account>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<BankTransaction>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<PurchasePlan>()), 0)
    }

    // MARK: - Split / Currency

    func testSalarySplitProportionalAndSingleMember() {
        let alex = Member(name: "Alex", monthlyIncome: 2400, sortOrder: 0, colorHex: "000000")
        let sam = Member(name: "Sam", monthlyIncome: 1800, sortOrder: 1, colorHex: "000000")
        let split = FinanceEngine.salarySplit(members: [sam, alex])
        XCTAssertEqual(split.a, 2400.0 / 4200.0, accuracy: 0.0001)
        XCTAssertEqual(split.b, 1800.0 / 4200.0, accuracy: 0.0001)
        XCTAssertEqual(split.a + split.b, 1, accuracy: 0.0001)

        let single = FinanceEngine.salarySplit(members: [alex])
        XCTAssertEqual(single.a, 1.0, accuracy: 0.0001)
        XCTAssertEqual(single.b, 0.0, accuracy: 0.0001)
    }

    func testCurrencyConversionWithFallbackRates() {
        let rates = [
            CurrencyRate(code: "USD", rate: 1.0720),
            CurrencyRate(code: "CLP", rate: 1079.67),
            CurrencyRate(code: "VES", rate: 1008.65)
        ]
        XCTAssertEqual(FinanceEngine.convertToEUR(107.20, currency: "USD", rates: rates), 100, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.convertToEUR(1079.67, currency: "CLP", rates: rates), 1, accuracy: 0.0001)
        XCTAssertEqual(FinanceEngine.convertToEUR(1008.65, currency: "VES", rates: rates), 1, accuracy: 0.0001)
        XCTAssertEqual(FinanceEngine.convert(100, from: "EUR", to: "USD", rates: rates), 107.20, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.convert(500, from: "EUR", to: "EUR", rates: rates), 500, accuracy: 0.001)
    }

    // MARK: - Ledger coherence

    func testLedgerKeepsAccountBalanceInSync() throws {
        let context = try makeContext()
        AppDataService.loadDemo(context: context)
        let account = try XCTUnwrap(try context.fetch(FetchDescriptor<Account>()).first(where: { $0.name == "Cuenta Nórdica" }))
        XCTAssertEqual(account.balance, 3250, accuracy: 0.001)

        LedgerService.addTransaction(
            account: account,
            date: Date(),
            concept: "Ingreso extra",
            signedAmount: 100,
            category: "Ingresos",
            isFixed: false,
            note: "",
            context: context
        )
        XCTAssertEqual(account.balance, 3350, accuracy: 0.001)

        let tx = try XCTUnwrap(try context.fetch(FetchDescriptor<BankTransaction>()).first(where: { $0.concept == "Ingreso extra" }))
        LedgerService.updateTransaction(
            tx,
            account: account,
            date: tx.date,
            concept: "Gasto corregido",
            signedAmount: -30,
            category: "Otros",
            isFixed: false,
            note: "",
            context: context
        )
        // 3350 + (-30 - 100) = 3220
        XCTAssertEqual(account.balance, 3220, accuracy: 0.001)

        LedgerService.deleteTransaction(tx, account: account, context: context)
        // 3220 - (-30) = 3250
        XCTAssertEqual(account.balance, 3250, accuracy: 0.001)
    }

    func testImportAdjustsBalanceOnlyWhenRequested() throws {
        let context = try makeContext()
        AppDataService.loadDemo(context: context)
        let account = try XCTUnwrap(try context.fetch(FetchDescriptor<Account>()).first(where: { $0.name == "Cuenta Nórdica" }))
        let base = account.balance

        let drafts = [
            CSVTransactionDraft(date: Date(), concept: "Compra", amount: -50, category: "Otros", isDuplicate: false, selected: true),
            CSVTransactionDraft(date: Date(), concept: "Devolución", amount: 20, category: "Otros", isDuplicate: false, selected: true),
            CSVTransactionDraft(date: Date(), concept: "Duplicado", amount: -999, category: "Otros", isDuplicate: true, selected: false)
        ]
        let count = LedgerService.importTransactions(drafts, into: account, adjustBalance: true, context: context)
        XCTAssertEqual(count, 2)
        XCTAssertEqual(account.balance, base - 30, accuracy: 0.001)

        let drafts2 = [CSVTransactionDraft(date: Date(), concept: "Histórico", amount: -100, category: "Otros", isDuplicate: false, selected: true)]
        _ = LedgerService.importTransactions(drafts2, into: account, adjustBalance: false, context: context)
        XCTAssertEqual(account.balance, base - 30, accuracy: 0.001)
    }

    // MARK: - Broker

    func testBrokerRecalculationAfterPriceChange() throws {
        let context = try makeContext()
        AppDataService.loadDemo(context: context)
        let broker = try XCTUnwrap(try context.fetch(FetchDescriptor<Account>()).first(where: { $0.name == "Broker Global" }))
        let positions = try context.fetch(FetchDescriptor<BrokerPosition>()).filter { $0.accountID == broker.id }
        let snapshots = try context.fetch(FetchDescriptor<PortfolioSnapshot>()).filter { $0.accountID == broker.id }
        let voo = try XCTUnwrap(positions.first(where: { $0.ticker == "VOO" }))

        XCTAssertEqual(FinanceEngine.brokerTotalValue(positions: positions, cash: broker.cashBalance), 4135, accuracy: 0.001)

        voo.currentPrice = 515
        let newTotal = FinanceEngine.recalculateBroker(
            account: broker,
            positions: positions,
            snapshots: snapshots,
            context: context,
            referenceDate: Date()
        )
        // 4135 + 4 * (515 - 460) = 4355
        XCTAssertEqual(newTotal, 4355, accuracy: 0.001)
        XCTAssertEqual(broker.balance, 4355, accuracy: 0.001)
        let latest = snapshots.sorted { $0.date < $1.date }.last
        XCTAssertEqual(latest?.value ?? 0, 4355, accuracy: 0.001)
    }

    // MARK: - FX service parsing

    func testFXServiceParsesTrackedRates() throws {
        let json = """
        {"result":"success","base_code":"EUR","rates":{"USD":1.0832,"CLP":1052.4,"VES":912.75,"GBP":0.86}}
        """.data(using: .utf8)!
        let parsed = try FXRateService.parseRates(data: json)
        XCTAssertEqual(parsed["USD"] ?? 0, 1.0832, accuracy: 0.0001)
        XCTAssertEqual(parsed["CLP"] ?? 0, 1052.4, accuracy: 0.0001)
        XCTAssertEqual(parsed["VES"] ?? 0, 912.75, accuracy: 0.0001)
        XCTAssertEqual(parsed.count, 3)

        let bad = """
        {"result":"error","rates":{"USD":1.0}}
        """.data(using: .utf8)!
        XCTAssertThrowsError(try FXRateService.parseRates(data: bad))
    }

    func testFXFallbackRates() {
        XCTAssertEqual(FXRateService.fallbackRates["USD"] ?? 0, 1.0720, accuracy: 0.0001)
        XCTAssertEqual(FXRateService.fallbackRates["CLP"] ?? 0, 1079.67, accuracy: 0.0001)
        XCTAssertEqual(FXRateService.fallbackRates["VES"] ?? 0, 1008.65, accuracy: 0.0001)
    }

    // MARK: - CSV

    func testCSVParseSupportsSemicolonAndComma() throws {
        let semicolonCSV = """
        Banco Ejemplo
        Fecha;Concepto;Importe;Categoria
        04/12/2026;Mercadona;-45,90;
        05/12/2026;Nómina diciembre;2.400,00;
        """
        let semicolon = try CSVService.parseTransactions(text: semicolonCSV)
        XCTAssertEqual(semicolon.count, 2)
        XCTAssertEqual(semicolon[0].amount, -45.90, accuracy: 0.001)
        XCTAssertEqual(semicolon[0].category, "Alimentación")
        XCTAssertEqual(semicolon[1].amount, 2400, accuracy: 0.001)
        XCTAssertEqual(semicolon[1].category, "Ingresos")

        let commaCSV = """
        date,description,amount
        2026-12-04,"Compra, tienda",-10.50
        2026-12-05,Transporte,-20.00
        """
        let comma = try CSVService.parseTransactions(text: commaCSV)
        XCTAssertEqual(comma.count, 2)
        XCTAssertEqual(comma[0].concept, "Compra, tienda")
        XCTAssertEqual(comma[0].amount, -10.50, accuracy: 0.001)
        XCTAssertEqual(comma[1].category, "Transporte")
    }

    func testCSVDuplicateDetectionAndRoundTripExport() throws {
        let context = try makeContext()
        AppDataService.loadDemo(context: context)
        let account = try XCTUnwrap(try context.fetch(FetchDescriptor<Account>()).first(where: { $0.name == "Cuenta Nórdica" }))
        let transactions = try context.fetch(FetchDescriptor<BankTransaction>()).filter { $0.accountID == account.id }
        let exported = CSVService.transactionsCSV(transactions: transactions, accountName: account.name, currency: account.currencyCode)
        XCTAssertTrue(exported.hasPrefix("Fecha;Concepto;Importe;Categoria;Fijo;Nota"))

        let existingKeys = Set(transactions.map { tx in
            CSVService.transactionKey(date: tx.date, concept: tx.concept, amount: tx.amount, note: tx.note, isFixed: tx.isFixed)
        })
        let drafts = try CSVService.parseTransactions(text: exported, existingKeys: existingKeys)
        XCTAssertEqual(drafts.count, transactions.count)
        XCTAssertTrue(drafts.allSatisfy { $0.isDuplicate })
        XCTAssertTrue(drafts.allSatisfy { !$0.selected })
    }

    func testCSVAmountAndDateParsing() {
        XCTAssertEqual(CSVService.parseAmount("1.234,56") ?? 0, 1234.56, accuracy: 0.001)
        XCTAssertEqual(CSVService.parseAmount("-45,90") ?? 0, -45.90, accuracy: 0.001)
        XCTAssertEqual(CSVService.parseAmount("(12,50)") ?? 0, -12.50, accuracy: 0.001)
        XCTAssertEqual(CSVService.parseAmount("1.234") ?? 0, 1234, accuracy: 0.001)
        XCTAssertNil(CSVService.parseAmount(""))
        XCTAssertNotNil(CSVService.parseDate("04/12/2026"))
        XCTAssertNotNil(CSVService.parseDate("2026-12-04"))
        XCTAssertNil(CSVService.parseDate("no es fecha"))
    }

    // MARK: - XLSX / PDF import

    func testXLSXReaderAndStatementDraftsFromFixture() throws {
        let bundle = Bundle(for: CasaFinTests.self)
        let url = try XCTUnwrap(bundle.url(forResource: "statement", withExtension: "xlsx"), "Fixture statement.xlsx no encontrada en el bundle de tests")
        let data = try Data(contentsOf: url)
        let rows = try XLSXReader.rows(from: data)
        XCTAssertEqual(rows.count, 3)
        XCTAssertEqual(rows[0], ["Fecha", "Concepto", "Importe"])
        XCTAssertEqual(rows[1][1], "Supermercado")
        XCTAssertEqual(rows[2][1], "Nómina diciembre")

        let drafts = try CSVService.parseTransactions(rows: rows)
        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts[0].amount, -45.90, accuracy: 0.001)
        XCTAssertEqual(drafts[0].category, "Alimentación")
        let components = Calendar.current.dateComponents([.year, .month, .day], from: drafts[0].date)
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 12)
        XCTAssertEqual(components.day, 4)
        XCTAssertEqual(drafts[1].amount, 2400, accuracy: 0.001)
        XCTAssertEqual(drafts[1].category, "Ingresos")
    }

    func testPDFStatementParserFromGeneratedPDF() throws {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 600, height: 300))
        let data = renderer.pdfData { context in
            context.beginPage()
            let text = """
            Extracto de ejemplo
            04/12/2026 Supermercado Mercadona -45,90
            05/12/2026 Nómina diciembre 2.400,00
            """ as NSString
            text.draw(at: CGPoint(x: 30, y: 30), withAttributes: [.font: UIFont.systemFont(ofSize: 14)])
        }
        let drafts = try PDFStatementParser.drafts(data: data, existingKeys: [])
        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts[0].amount, -45.90, accuracy: 0.001)
        XCTAssertEqual(drafts[0].category, "Alimentación")
        XCTAssertEqual(drafts[1].amount, 2400, accuracy: 0.001)
        XCTAssertEqual(drafts[1].category, "Ingresos")
    }

    func testPDFLineParserHandlesAmountAndBalance() {
        let text = """
        04/12/2026 COMPRA TARJETA 45,90 1.234,56
        06/12/2026 TRANSFERENCIA RECIBIDA 1.500,00 2.734,56
        """
        let drafts = PDFStatementParser.parse(text: text)
        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts[0].amount, -45.90, accuracy: 0.001)
        XCTAssertEqual(drafts[1].amount, 1500, accuracy: 0.001)
        // Mismo archivo dos veces: deduplicación
        let keys = Set([CSVService.transactionKey(date: drafts[0].date, concept: drafts[0].concept, amount: drafts[0].amount)])
        let again = PDFStatementParser.parse(text: text, existingKeys: keys)
        XCTAssertTrue(again[0].isDuplicate)
        XCTAssertFalse(again[0].selected)
    }

    func testStatementImportServiceRoutesXLSXAndPDF() async throws {
        let bundle = Bundle(for: CasaFinTests.self)
        let xlsxURL = try XCTUnwrap(bundle.url(forResource: "statement", withExtension: "xlsx"))
        let xlsxDrafts = try await StatementImportService.drafts(from: xlsxURL, existingKeys: [])
        XCTAssertEqual(xlsxDrafts.count, 2)
        XCTAssertEqual(xlsxDrafts[0].amount, -45.90, accuracy: 0.001)

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 600, height: 300))
        let pdfData = renderer.pdfData { context in
            context.beginPage()
            let text = "Extracto\n04/12/2026 Supermercado -45,90\n05/12/2026 Nómina 2.400,00" as NSString
            text.draw(at: CGPoint(x: 30, y: 30), withAttributes: [.font: UIFont.systemFont(ofSize: 14)])
        }
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("kaza-import-\(UUID().uuidString).pdf")
        try pdfData.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let pdfDrafts = try await StatementImportService.drafts(from: tempURL, existingKeys: [])
        XCTAssertEqual(pdfDrafts.count, 2)
        XCTAssertEqual(pdfDrafts[0].amount, -45.90, accuracy: 0.001)
        XCTAssertEqual(pdfDrafts[1].amount, 2400, accuracy: 0.001)
    }

    // MARK: - Backup

    func testBackupRoundTripRestoresAllData() throws {
        let context = try makeContext()
        AppDataService.loadDemo(context: context)

        let backup = try BackupService.makeBackup(context: context)
        let data = Data(backup.document.text.utf8)
        let decoded = try BackupService.decode(data: data)
        XCTAssertEqual(decoded.summary.members, 2)
        XCTAssertEqual(decoded.summary.accounts, 5)
        XCTAssertEqual(decoded.summary.transactions, 30)
        XCTAssertEqual(decoded.summary.positions, 3)
        XCTAssertEqual(decoded.summary.orders, 4)
        XCTAssertEqual(decoded.summary.expenses, 8)
        XCTAssertEqual(decoded.summary.purchasePlans, 2)

        AppDataService.deleteAll(context: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Account>()), 0)

        BackupService.restore(payload: decoded.payload, context: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Member>()), 2)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Account>()), 5)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<BankTransaction>()), 30)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<BrokerPosition>()), 3)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<BrokerOrder>()), 4)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<PortfolioSnapshot>()), 6)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ExpenseItem>()), 8)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<PurchasePlan>()), 2)
        let broker = try XCTUnwrap(try context.fetch(FetchDescriptor<Account>()).first(where: { $0.name == "Broker Global" }))
        XCTAssertEqual(broker.balance, 4135, accuracy: 0.001)

        XCTAssertThrowsError(try BackupService.decode(data: Data("no json".utf8)))
    }

    // MARK: - Simulator projection

    func testProjection12MonthsWithInstallments() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
        let rates = [
            CurrencyRate(code: "USD", rate: 1.0720),
            CurrencyRate(code: "CLP", rate: 1079.67),
            CurrencyRate(code: "VES", rate: 1008.65)
        ]
        let plans = [
            PurchasePlan(item: "Portátil", price: 1200, currencyCode: "EUR", recipient: "Alex", months: 6, startDate: start),
            PurchasePlan(item: "Bicicleta", price: 600, currencyCode: "EUR", recipient: "Sam", months: 4, startDate: start)
        ]
        let projection = FinanceEngine.projection(
            plans: plans,
            baseMonthlyNetEUR: 1000,
            rates: rates,
            months: 12,
            from: start,
            calendar: calendar
        )
        XCTAssertEqual(projection.count, 12)
        XCTAssertEqual(projection[0].purchaseTotalEUR, 200 + 150, accuracy: 0.01)
        XCTAssertEqual(projection[0].netFlowEUR, 1000 - 350, accuracy: 0.01)
        XCTAssertEqual(projection[3].purchaseTotalEUR, 200 + 150, accuracy: 0.01)
        XCTAssertEqual(projection[4].purchaseTotalEUR, 200, accuracy: 0.01)
        XCTAssertEqual(projection[5].purchaseTotalEUR, 200, accuracy: 0.01)
        XCTAssertEqual(projection[6].purchaseTotalEUR, 0, accuracy: 0.01)
        XCTAssertEqual(projection[11].purchaseTotalEUR, 0, accuracy: 0.01)
        XCTAssertEqual(projection[11].netFlowEUR, 1000, accuracy: 0.01)
    }
}
