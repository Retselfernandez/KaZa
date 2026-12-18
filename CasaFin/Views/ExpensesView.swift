import SwiftUI
import SwiftData

struct ExpensesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ExpenseItem.sortOrder) private var expenses: [ExpenseItem]
    @Query private var rates: [CurrencyRate]

    @State private var viewModel = ExpensesViewModel()

    private var filtered: [ExpenseItem] {
        viewModel.filtered(expenses)
    }

    private var totalEUR: Double {
        viewModel.totalEUR(expenses, rates: rates)
    }

    private var fixedEUR: Double {
        viewModel.totalEUR(expenses, isFixed: true, rates: rates)
    }

    private var variableEUR: Double {
        viewModel.totalEUR(expenses, isFixed: false, rates: rates)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    summaryCard
                    filters
                    if filtered.isEmpty {
                        EmptyStateView(
                            icon: "cart",
                            title: "Sin gastos con estos filtros",
                            message: "Cambia los filtros o crea un gasto nuevo con el botón +."
                        )
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(filtered) { expense in
                                expenseRow(expense)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Gastos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.startNew()
                    } label: {
                        Label("Nuevo gasto", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $viewModel.showEditor) {
                ExpenseEditorView(existing: viewModel.editingExpense)
            }
            .confirmationDialog(
                "¿Eliminar gasto?",
                isPresented: Binding(get: { viewModel.expenseToDelete != nil }, set: { if !$0 { viewModel.expenseToDelete = nil } }),
                titleVisibility: .visible
            ) {
                if let expense = viewModel.expenseToDelete {
                    Button("Eliminar \(expense.name)", role: .destructive) {
                        viewModel.delete(expense, context: context)
                        viewModel.expenseToDelete = nil
                    }
                }
                Button("Cancelar", role: .cancel) { viewModel.expenseToDelete = nil }
            } message: {
                Text("Dejará de contar en el plan mensual.")
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("GASTOS FIJOS Y VARIABLES (EUR/MES)")
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Color.accentGreen.opacity(0.9))
            Text(totalEUR.money("EUR"))
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(Color.ink)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            HStack {
                Label("Fijos \(fixedEUR.money("EUR"))", systemImage: "lock.fill")
                    .foregroundStyle(Color.warn)
                Spacer()
                Label("Variables \(variableEUR.money("EUR"))", systemImage: "cart.fill")
                    .foregroundStyle(Color.accentBlue)
            }
            .font(.caption.weight(.semibold))
            Text("Plan mensual: estos gastos no modifican los saldos bancarios. Los importes en CLP, VES o USD se convierten con las tasas actuales.")
                .font(.caption2)
                .foregroundStyle(Color.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Color.accentSoft, Color.appCard], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.accentGreen.opacity(0.18), lineWidth: 1))
    }

    private var filters: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(ExpenseTypeFilter.allCases) { filter in
                    FilterChip(title: filter.rawValue, isSelected: viewModel.typeFilter == filter) {
                        viewModel.typeFilter = filter
                    }
                }
            }
            HStack {
                Text("Moneda")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.muted)
                Spacer()
                Picker("Moneda", selection: $viewModel.currencyFilter) {
                    ForEach(viewModel.currencies, id: \.self) { code in
                        Text(code == "Todas" ? "Todas las monedas" : code).tag(code)
                    }
                }
                .tint(Color.accentGreen)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.line, lineWidth: 1))
        }
    }

    private func expenseRow(_ expense: ExpenseItem) -> some View {
        HStack(spacing: 10) {
            CategoryIcon(category: expense.category, tint: expense.isFixed ? Color.warn : Color.accentBlue, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(expense.active ? Color.ink : Color.muted)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(expense.category)
                    Text("·")
                    Badge(text: expense.isFixed ? "Fijo" : "Variable", color: expense.isFixed ? Color.warn : Color.accentBlue)
                    if !expense.active {
                        Badge(text: "Inactivo", color: Color.muted)
                    }
                }
                .font(.caption)
                .foregroundStyle(Color.muted)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Text(expense.amount.money(expense.currencyCode))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.ink)
                    .monospacedDigit()
                    .lineLimit(1)
                if FinanceEngine.normalizedCurrency(expense.currencyCode) != "EUR" {
                    Text("≈ \(FinanceEngine.convertToEUR(expense.amount, currency: expense.currencyCode, rates: rates).money("EUR"))")
                        .font(.caption2)
                        .foregroundStyle(Color.muted)
                } else {
                    Text(expense.currencyCode)
                        .font(.caption2)
                        .foregroundStyle(Color.muted)
                }
            }
            Menu {
                Button {
                    viewModel.startEdit(expense)
                } label: {
                    Label("Editar", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    viewModel.expenseToDelete = expense
                } label: {
                    Label("Eliminar", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.muted)
                    .frame(width: 24, height: 36)
            }
        }
        .appCard(padding: 13)
    }
}

struct ExpenseEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let existing: ExpenseItem?

    @State private var name: String
    @State private var amountText: String
    @State private var currencyCode: String
    @State private var isFixed: Bool
    @State private var category: String
    @State private var active: Bool

    private let currencies = ["EUR", "USD", "CLP", "VES"]

    init(existing: ExpenseItem?) {
        self.existing = existing
        _name = State(initialValue: existing?.name ?? "")
        _amountText = State(initialValue: existing.map { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), $0.amount) } ?? "")
        _currencyCode = State(initialValue: existing?.currencyCode ?? "EUR")
        _isFixed = State(initialValue: existing?.isFixed ?? true)
        _category = State(initialValue: existing?.category ?? "Otros")
        _active = State(initialValue: existing?.active ?? true)
    }

    private var parsedAmount: Double? {
        guard let value = CSVService.parseAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Gasto recurrente") {
                    TextField("Nombre (ej. Alquiler)", text: $name)
                    TextField("Importe mensual", text: $amountText)
                        .keyboardType(.decimalPad)
                    Picker("Moneda", selection: $currencyCode) {
                        ForEach(currencies, id: \.self) { code in
                            Text("\(code) · \(GeoInfo.currencyName(code))").tag(code)
                        }
                    }
                    Picker("Tipo", selection: $isFixed) {
                        Text("Fijo").tag(true)
                        Text("Variable").tag(false)
                    }
                    .pickerStyle(.segmented)
                    Picker("Categoría", selection: $category) {
                        ForEach(CategoryCatalog.all.filter { $0 != "Ingresos" }, id: \.self) { item in
                            Text(item).tag(item)
                        }
                    }
                    Toggle("Activo", isOn: $active)
                }
                Section {
                    Text("Los gastos activos se descuentan del flujo mensual proyectado y del reparto por sueldo.")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
            }
            .navigationTitle(existing == nil ? "Nuevo gasto" : "Editar gasto")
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
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing {
            existing.name = cleanName
            existing.amount = amount
            existing.currencyCode = currencyCode
            existing.isFixed = isFixed
            existing.category = category
            existing.active = active
        } else {
            let existingExpenses = (try? context.fetch(FetchDescriptor<ExpenseItem>())) ?? []
            let nextOrder = (existingExpenses.map(\.sortOrder).max() ?? -1) + 1
            context.insert(ExpenseItem(
                name: cleanName,
                amount: amount,
                currencyCode: currencyCode,
                isFixed: isFixed,
                category: category,
                active: active,
                sortOrder: nextOrder
            ))
        }
        try? context.save()
        dismiss()
    }
}
