import SwiftUI
import SwiftData
import Charts

struct SimulatorView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \PurchasePlan.createdAt) private var plans: [PurchasePlan]
    @Query(sort: \Member.sortOrder) private var members: [Member]
    @Query(sort: \ExpenseItem.sortOrder) private var expenses: [ExpenseItem]
    @Query private var rates: [CurrencyRate]

    @State private var viewModel = SimulatorViewModel()

    private var sortedMembers: [Member] { members.sorted { $0.sortOrder < $1.sortOrder } }
    private var nameA: String { sortedMembers.first?.name ?? "Persona 1" }
    private var nameB: String { sortedMembers.dropFirst().first?.name ?? "Persona 2" }
    private var colorA: Color { Color(hex: sortedMembers.first?.colorHex ?? "1F6F5C") }
    private var colorB: Color { Color(hex: sortedMembers.dropFirst().first?.colorHex ?? "2F7DD1") }
    private var split: (a: Double, b: Double) { FinanceEngine.salarySplit(members: sortedMembers) }

    private var sortedPlans: [PurchasePlan] { viewModel.plans(plans) }
    private var monthlyTotalEUR: Double {
        viewModel.totalMonthlyEUR(in: Date(), plans: sortedPlans, rates: rates)
    }
    private var baseNetEUR: Double {
        FinanceEngine.baseMonthlyNetEUR(members: sortedMembers, expenses: expenses, rates: rates)
    }
    private var projection: [MonthlyProjection] {
        viewModel.projection(plans: sortedPlans, members: sortedMembers, expenses: expenses, rates: rates)
    }
    private var firstMonthNetEUR: Double {
        projection.first?.netFlowEUR ?? baseNetEUR
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summaryCard
                    plansSection
                    projectionSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Simulador")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.showAddSheet = true
                    } label: {
                        Label("Simular compra", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $viewModel.showAddSheet) {
                SimulatorPurchaseSheet(members: sortedMembers, rates: rates) { name, price, currency, recipient, months in
                    viewModel.addPlan(name: name, price: price, currency: currency, recipient: recipient, months: months, context: context)
                }
            }
            .confirmationDialog(
                "¿Eliminar compra simulada?",
                isPresented: Binding(get: { viewModel.planToDelete != nil }, set: { if !$0 { viewModel.planToDelete = nil } }),
                titleVisibility: .visible
            ) {
                if let plan = viewModel.planToDelete {
                    Button("Eliminar \(plan.item) de \(plan.recipient)", role: .destructive) {
                        viewModel.delete(plan, context: context)
                        viewModel.planToDelete = nil
                    }
                }
                Button("Cancelar", role: .cancel) { viewModel.planToDelete = nil }
            } message: {
                Text("Se recalculará la proyección a 12 meses.")
            }
        }
    }

    // MARK: - Summary

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("COMPRA A FUTURO")
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Color.accentGreen.opacity(0.9))
            Text(monthlyTotalEUR.money("EUR") + " / mes")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(Color.accentGreen)
                .minimumScaleFactor(0.55)
                .lineLimit(1)
            Text("Cuotas mensuales de las compras simuladas")
                .font(.subheadline)
                .foregroundStyle(Color.muted)
            Text("Las compras del simulador no modifican tus cuentas ni movimientos reales.")
                .font(.caption)
                .foregroundStyle(Color.muted)
            Divider()
            HStack(spacing: 8) {
                summaryMetric("Ingresos − gastos", baseNetEUR.money("EUR"), color: Color.ink)
                summaryMetric("Tras compras", firstMonthNetEUR.money("EUR"), color: firstMonthNetEUR >= 0 ? Color.accentGreen : Color.bad)
            }
            Text("Reparto automático: \(nameA) \(split.a.percent()) · \(nameB) \(split.b.percent())")
                .font(.caption)
                .foregroundStyle(Color.muted)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Color.accentSoft, Color.appCard], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.accentGreen.opacity(0.18), lineWidth: 1))
    }

    private func summaryMetric(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.muted)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)
                .minimumScaleFactor(0.65)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.appCard.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Plans

    private var plansSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Compras planificadas", trailing: "\(sortedPlans.count)")
            if sortedPlans.isEmpty {
                EmptyStateView(
                    icon: "bag",
                    title: "Sin compras simuladas",
                    message: "Añade una compra con el botón + para ver su cuota mensual y cómo afecta al flujo de caja."
                )
            } else {
                ForEach(sortedPlans) { plan in
                    planCard(plan)
                }
            }
            Button {
                viewModel.showAddSheet = true
            } label: {
                Label("Simular nueva compra", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accentGreen)
        }
    }

    private func planCard(_ plan: PurchasePlan) -> some View {
        let monthly = plan.monthlyPayment
        let monthlyEUR = FinanceEngine.convertToEUR(monthly, currency: plan.currencyCode, rates: rates)
        let priceEUR = FinanceEngine.convertToEUR(plan.price, currency: plan.currencyCode, rates: rates)
        let partA = monthlyEUR * split.a
        let partB = monthlyEUR * split.b
        return VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(plan.item)
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text("Para \(plan.recipient) · desde \(plan.startDate.monthTitle)")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
                Spacer()
                Menu {
                    Button(role: .destructive) {
                        viewModel.planToDelete = plan
                    } label: {
                        Label("Eliminar", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.muted)
                        .frame(width: 28, height: 28)
                }
            }

            HStack {
                Label("Total \(plan.price.money(plan.currencyCode))", systemImage: "tag.fill")
                Spacer()
                Label("\(plan.months) mes\(plan.months == 1 ? "" : "es")", systemImage: "calendar")
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.muted)

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cuota mensual")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                    Text(monthly.money(plan.currencyCode))
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Color.ink)
                }
                Spacer()
                if FinanceEngine.normalizedCurrency(plan.currencyCode) != "EUR" {
                    Text("≈ \(monthlyEUR.money("EUR"))/mes · total ≈ \(priceEUR.money("EUR"))")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                        .multilineTextAlignment(.trailing)
                } else {
                    Text("Sin intereses")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
            }

            Divider()

            VStack(spacing: 6) {
                splitRow(name: nameA, color: colorA, share: split.a, amount: partA)
                splitRow(name: nameB, color: colorB, share: split.b, amount: partB)
                SplitBar(leadingShare: split.a, leadingColor: colorA, trailingColor: colorB)
            }
        }
        .appCard(padding: 14)
    }

    private func splitRow(name: String, color: Color, share: Double, amount: Double) -> some View {
        HStack {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(name).font(.caption.weight(.semibold)).foregroundStyle(Color.ink)
            }
            Spacer()
            Text("\(share.percent()) · \(amount.money("EUR"))/mes")
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.muted)
        }
    }

    // MARK: - Projection

    private var projectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Proyección de flujo a 12 meses", trailing: "EUR")
            VStack(alignment: .leading, spacing: 12) {
                Text("Barras: flujo neto mensual tras fijos, variables y compras · Línea: cuotas de compras.")
                    .font(.caption)
                    .foregroundStyle(Color.muted)

                Chart {
                    ForEach(projection) { item in
                        BarMark(
                            x: .value("Mes", item.shortLabel),
                            y: .value("Flujo neto", item.netFlowEUR)
                        )
                        .foregroundStyle(item.netFlowEUR >= 0 ? Color.accentGreen : Color.bad)
                        .cornerRadius(4)

                        LineMark(
                            x: .value("Mes", item.shortLabel),
                            y: .value("Cuotas", item.purchaseTotalEUR)
                        )
                        .foregroundStyle(Color.warn)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .symbol(Circle())
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine().foregroundStyle(Color.line)
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(amount.formatted(.number.notation(.compactName).locale(Locale(identifier: "es_ES"))))
                                    .font(.caption2)
                                    .foregroundStyle(Color.muted)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: projection.map(\.shortLabel)) { value in
                        AxisValueLabel {
                            if let label = value.as(String.self) {
                                Text(label)
                                    .font(.system(size: 8, weight: .medium))
                                    .foregroundStyle(Color.muted)
                            }
                        }
                    }
                }
                .frame(height: 230)

                Divider()

                VStack(spacing: 8) {
                    ForEach(projection) { item in
                        HStack {
                            Text(item.title)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Color.ink)
                            Spacer()
                            Text("Cuotas \(item.purchaseTotalEUR.money("EUR"))")
                                .font(.caption)
                                .foregroundStyle(Color.warn)
                                .monospacedDigit()
                            Text(item.netFlowEUR.signedMoney("EUR"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(item.netFlowEUR >= 0 ? Color.accentGreen : Color.bad)
                                .monospacedDigit()
                                .frame(width: 86, alignment: .trailing)
                        }
                    }
                }
            }
            .appCard()
        }
    }
}

// MARK: - Add purchase sheet

struct SimulatorPurchaseSheet: View {
    @Environment(\.dismiss) private var dismiss
    let members: [Member]
    let rates: [CurrencyRate]
    let onSave: (String, Double, String, String, Int) -> Void

    @State private var name = ""
    @State private var priceText = ""
    @State private var currency = "EUR"
    @State private var recipient = ""
    @State private var months = 4

    private let currencies = ["EUR", "USD", "CLP", "VES"]

    private var sortedMembers: [Member] { members.sorted { $0.sortOrder < $1.sortOrder } }
    private var split: (a: Double, b: Double) { FinanceEngine.salarySplit(members: sortedMembers) }
    private var parsedPrice: Double? {
        guard let value = CSVService.parseAmount(priceText), value > 0 else { return nil }
        return value
    }
    private var monthly: Double {
        guard let price = parsedPrice, months > 0 else { return 0 }
        return price / Double(months)
    }
    private var monthlyEUR: Double {
        FinanceEngine.convertToEUR(monthly, currency: currency, rates: rates)
    }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !recipient.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && parsedPrice != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Compra a futuro") {
                    TextField("Nombre (ej. Guardarropa)", text: $name)
                    TextField("Precio total", text: $priceText)
                        .keyboardType(.decimalPad)
                    Picker("Moneda", selection: $currency) {
                        ForEach(currencies, id: \.self) { code in
                            Text("\(code) · \(GeoInfo.currencyName(code))").tag(code)
                        }
                    }
                    TextField("Destinatario (ej. Alex, Sam)", text: $recipient)
                    Stepper(value: $months, in: 1...36) {
                        HStack {
                            Text("Nº de meses")
                            Spacer()
                            Text("\(months)")
                                .font(.headline)
                                .foregroundStyle(Color.accentGreen)
                        }
                    }
                    HStack(spacing: 8) {
                        ForEach([3, 4, 6, 12], id: \.self) { option in
                            Button("\(option) m") { months = option }
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(months == option ? Color.accentGreen : Color.appBackground)
                                .foregroundStyle(months == option ? Color.white : Color.ink)
                                .clipShape(Capsule())
                                .buttonStyle(.plain)
                        }
                    }
                }

                Section("Simulación") {
                    HStack {
                        Text("Cuota mensual")
                        Spacer()
                        Text(monthly > 0 ? monthly.money(currency) : "—")
                            .font(.headline)
                            .foregroundStyle(Color.accentGreen)
                    }
                    if FinanceEngine.normalizedCurrency(currency) != "EUR" && monthly > 0 {
                        HStack {
                            Text("En euros")
                            Spacer()
                            Text("≈ \(monthlyEUR.money("EUR"))/mes")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.muted)
                        }
                    }
                    if monthlyEUR > 0 {
                        splitPreview
                    }
                }

                Section {
                    Text("El reparto se calcula automáticamente según los sueldos base de Ajustes.")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
            }
            .navigationTitle("Simular compra")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        guard let price = parsedPrice else { return }
                        onSave(
                            name.trimmingCharacters(in: .whitespacesAndNewlines),
                            price,
                            currency,
                            recipient.trimmingCharacters(in: .whitespacesAndNewlines),
                            months
                        )
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }

    private var splitPreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(sortedMembers.enumerated()), id: \.element.id) { index, member in
                let share = index == 0 ? split.a : split.b
                HStack {
                    Circle().fill(Color(hex: member.colorHex)).frame(width: 8, height: 8)
                    Text(member.name)
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Text("\(share.percent()) · \((monthlyEUR * share).money("EUR"))/mes")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.muted)
                }
            }
            SplitBar(
                leadingShare: split.a,
                leadingColor: Color(hex: sortedMembers.first?.colorHex ?? "1F6F5C"),
                trailingColor: Color(hex: sortedMembers.dropFirst().first?.colorHex ?? "2F7DD1")
            )
        }
        .padding(.vertical, 4)
    }
}
