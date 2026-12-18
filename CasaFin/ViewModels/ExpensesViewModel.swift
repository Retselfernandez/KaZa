import Foundation
import SwiftData
import Observation

enum ExpenseTypeFilter: String, CaseIterable, Identifiable {
    case all = "Todos"
    case fixed = "Fijos"
    case variable = "Variables"

    var id: String { rawValue }
}

@MainActor
@Observable
final class ExpensesViewModel {
    var typeFilter: ExpenseTypeFilter = .all
    var currencyFilter = "Todas"
    var showEditor = false
    var editingExpense: ExpenseItem?
    var expenseToDelete: ExpenseItem?

    let currencies = ["Todas", "EUR", "USD", "CLP", "VES"]

    func filtered(_ expenses: [ExpenseItem]) -> [ExpenseItem] {
        expenses
            .filter { expense in
                let typeOK: Bool
                switch typeFilter {
                case .all: typeOK = true
                case .fixed: typeOK = expense.isFixed
                case .variable: typeOK = !expense.isFixed
                }
                let currencyOK = currencyFilter == "Todas" || expense.currencyCode.uppercased() == currencyFilter
                return typeOK && currencyOK
            }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    func totalEUR(_ expenses: [ExpenseItem], rates: [CurrencyRate]) -> Double {
        FinanceEngine.expensesTotalEUR(expenses: expenses.filter { $0.active }, rates: rates)
    }

    func totalEUR(_ expenses: [ExpenseItem], isFixed: Bool, rates: [CurrencyRate]) -> Double {
        FinanceEngine.expensesTotalEUR(expenses: expenses, isFixed: isFixed, rates: rates)
    }

    func startNew() {
        editingExpense = nil
        showEditor = true
    }

    func startEdit(_ expense: ExpenseItem) {
        editingExpense = expense
        showEditor = true
    }

    func delete(_ expense: ExpenseItem, context: ModelContext) {
        context.delete(expense)
        try? context.save()
    }
}
