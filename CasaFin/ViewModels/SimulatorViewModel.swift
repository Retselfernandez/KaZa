import Foundation
import SwiftData
import Observation

@MainActor
@Observable
final class SimulatorViewModel {
    var showAddSheet = false
    var planToDelete: PurchasePlan?

    func plans(_ plans: [PurchasePlan]) -> [PurchasePlan] {
        plans.sorted { $0.createdAt < $1.createdAt }
    }

    func totalMonthlyEUR(in month: Date, plans: [PurchasePlan], rates: [CurrencyRate]) -> Double {
        plans.reduce(0) { partial, plan in
            let native = FinanceEngine.purchaseAmount(plan, in: month)
            return partial + FinanceEngine.convertToEUR(native, currency: plan.currencyCode, rates: rates)
        }
    }

    func projection(
        plans: [PurchasePlan],
        members: [Member],
        expenses: [ExpenseItem],
        rates: [CurrencyRate],
        from startDate: Date = Date()
    ) -> [MonthlyProjection] {
        let base = FinanceEngine.baseMonthlyNetEUR(members: members, expenses: expenses, rates: rates)
        return FinanceEngine.projection(plans: plans, baseMonthlyNetEUR: base, rates: rates, months: 12, from: startDate)
    }

    func addPlan(name: String, price: Double, currency: String, recipient: String, months: Int, context: ModelContext) {
        let plan = PurchasePlan(
            item: name,
            price: price,
            currencyCode: currency,
            recipient: recipient,
            months: max(months, 1),
            startDate: FinanceEngine.startOfMonth(Date())
        )
        context.insert(plan)
        try? context.save()
    }

    func delete(_ plan: PurchasePlan, context: ModelContext) {
        context.delete(plan)
        try? context.save()
    }
}
