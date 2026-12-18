import SwiftUI
import SwiftData

struct BankTransactionEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let account: Account
    let existing: BankTransaction?
    let defaultDate: Date

    @State private var kind: TransactionKind
    @State private var concept: String
    @State private var amountText: String
    @State private var date: Date
    @State private var category: String
    @State private var isFixed: Bool
    @State private var note: String

    enum TransactionKind: String, CaseIterable, Identifiable {
        case expense = "Gasto"
        case income = "Ingreso"
        var id: String { rawValue }
    }

    init(account: Account, existing: BankTransaction?, defaultDate: Date) {
        self.account = account
        self.existing = existing
        self.defaultDate = defaultDate
        _kind = State(initialValue: (existing?.amount ?? -1) >= 0 ? .income : .expense)
        _concept = State(initialValue: existing?.concept ?? "")
        _amountText = State(initialValue: existing.map { abs($0.amount).number(decimals: 2) } ?? "")
        _date = State(initialValue: existing?.date ?? defaultDate)
        _category = State(initialValue: existing?.category ?? "Otros")
        _isFixed = State(initialValue: existing?.isFixed ?? false)
        _note = State(initialValue: existing?.note ?? "")
    }

    private var parsedAmount: Double? {
        guard let value = CSVService.parseAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !concept.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Movimiento en \(account.name)") {
                    Picker("Tipo", selection: $kind) {
                        ForEach(TransactionKind.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: kind) { _, newValue in
                        if newValue == .income { category = "Ingresos" }
                        else if category == "Ingresos" { category = "Otros" }
                    }
                    TextField("Concepto (ej. Supermercado)", text: $concept)
                    TextField("Importe (\(account.currencyCode))", text: $amountText)
                        .keyboardType(.decimalPad)
                    DatePicker("Fecha", selection: $date, displayedComponents: .date)
                }

                Section("Clasificación") {
                    Picker("Categoría", selection: $category) {
                        ForEach(CategoryCatalog.all, id: \.self) { item in
                            Text(item).tag(item)
                        }
                    }
                    Toggle("Es un gasto fijo", isOn: $isFixed)
                    TextField("Nota (opcional)", text: $note)
                }
            }
            .navigationTitle(existing == nil ? "Nuevo movimiento" : "Editar movimiento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        guard let amount = parsedAmount else { return }
        let signed = kind == .income ? amount : -amount
        let cleanConcept = concept.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing {
            LedgerService.updateTransaction(
                existing,
                account: account,
                date: date,
                concept: cleanConcept,
                signedAmount: signed,
                category: category,
                isFixed: isFixed,
                note: note,
                context: context
            )
        } else {
            LedgerService.addTransaction(
                account: account,
                date: date,
                concept: cleanConcept,
                signedAmount: signed,
                category: category,
                isFixed: isFixed,
                note: note,
                context: context
            )
        }
        dismiss()
    }
}
