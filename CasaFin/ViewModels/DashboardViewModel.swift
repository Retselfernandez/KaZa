import Foundation
import SwiftData
import Observation

struct DashboardSummary {
    let consolidatedBalanceEUR: Double
    let totalAssetsEUR: Double
    let totalLiabilitiesEUR: Double
    let goalCurrent: Double
    let goalTarget: Double
    let goalProgress: Double
    let monthlyIncomeEUR: Double
    let monthlyExpensesBudgetEUR: Double
    let splitA: Double
    let splitB: Double
    let splitExpenseA: Double
    let splitExpenseB: Double
    let flows: [MonthFlow]
}

@MainActor
@Observable
final class DashboardViewModel {
    var isRefreshingRates = false
    var refreshMessage: String?
    var lastSource: FXSource?
    var didAutoRefresh = false

    @ObservationIgnored private let fxService = FXRateService()

    func summary(
        members: [Member],
        accounts: [Account],
        transactions: [BankTransaction],
        positions: [BrokerPosition],
        expenses: [ExpenseItem],
        goal: SavingsGoal?,
        rates: [CurrencyRate]
    ) -> DashboardSummary {
        let split = FinanceEngine.salarySplit(members: members)
        let income = FinanceEngine.totalMonthlyIncome(members: members)
        let budgetExpenses = FinanceEngine.expensesTotalEUR(expenses: expenses, rates: rates)
        return DashboardSummary(
            consolidatedBalanceEUR: FinanceEngine.consolidatedBalanceEUR(accounts: accounts, positions: positions, rates: rates),
            totalAssetsEUR: FinanceEngine.totalAssetsEUR(accounts: accounts, positions: positions, rates: rates),
            totalLiabilitiesEUR: FinanceEngine.totalLiabilitiesEUR(accounts: accounts, positions: positions, rates: rates),
            goalCurrent: goal?.currentAmount ?? 0,
            goalTarget: goal?.targetAmount ?? 0,
            goalProgress: goal?.progress ?? 0,
            monthlyIncomeEUR: income,
            monthlyExpensesBudgetEUR: budgetExpenses,
            splitA: split.a,
            splitB: split.b,
            splitExpenseA: budgetExpenses * split.a,
            splitExpenseB: budgetExpenses * split.b,
            flows: FinanceEngine.monthlyFlows(transactions: transactions, accounts: accounts, rates: rates, maxMonths: 6)
        )
    }

    func refreshRates(context: ModelContext, rates: [CurrencyRate]) async {
        guard !isRefreshingRates else { return }
        isRefreshingRates = true
        let result = await fxService.refresh(context: context, existing: rates)
        lastSource = result.source
        refreshMessage = result.message
        isRefreshingRates = false
    }
}
