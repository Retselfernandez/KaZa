import Foundation
import SwiftData

/// Mantiene la coherencia entre movimientos y saldo de la cuenta.
/// El saldo de la cuenta se actualiza siempre que se crea, edita, elimina o importa un movimiento.
@MainActor
enum LedgerService {

    static func addTransaction(
        account: Account,
        date: Date,
        concept: String,
        signedAmount: Double,
        category: String,
        isFixed: Bool,
        note: String,
        context: ModelContext
    ) {
        let tx = BankTransaction(
            accountID: account.id,
            date: date,
            concept: concept,
            amount: signedAmount,
            category: category,
            isFixed: isFixed,
            note: note
        )
        context.insert(tx)
        account.balance += signedAmount
        try? context.save()
    }

    static func updateTransaction(
        _ transaction: BankTransaction,
        account: Account,
        date: Date,
        concept: String,
        signedAmount: Double,
        category: String,
        isFixed: Bool,
        note: String,
        context: ModelContext
    ) {
        let delta = signedAmount - transaction.amount
        transaction.date = date
        transaction.concept = concept
        transaction.amount = signedAmount
        transaction.category = category
        transaction.isFixed = isFixed
        transaction.note = note
        account.balance += delta
        try? context.save()
    }

    static func deleteTransaction(_ transaction: BankTransaction, account: Account, context: ModelContext) {
        account.balance -= transaction.amount
        context.delete(transaction)
        try? context.save()
    }

    /// Importa los borradores seleccionados. Si `adjustBalance` es true, suma el neto importado al saldo actual.
    @discardableResult
    static func importTransactions(
        _ drafts: [CSVTransactionDraft],
        into account: Account,
        adjustBalance: Bool,
        context: ModelContext
    ) -> Int {
        let selected = drafts.filter { $0.selected && !$0.isDuplicate }
        var net: Double = 0
        for draft in selected {
            context.insert(BankTransaction(
                accountID: account.id,
                date: draft.date,
                concept: draft.concept,
                amount: draft.amount,
                category: draft.category,
                isFixed: false,
                note: ""
            ))
            net += draft.amount
        }
        if adjustBalance {
            account.balance += net
        }
        try? context.save()
        return selected.count
    }
}
