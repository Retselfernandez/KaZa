import SwiftUI
import SwiftData
import Charts

struct BrokerPortfolioView: View {
    @Environment(\.modelContext) private var context
    let account: Account

    @Query private var allPositions: [BrokerPosition]
    @Query private var allOrders: [BrokerOrder]
    @Query private var allSnapshots: [PortfolioSnapshot]
    @Query private var rates: [CurrencyRate]

    @State private var viewModel = BrokerPortfolioViewModel()

    private var positions: [BrokerPosition] { viewModel.positions(for: account.id, all: allPositions) }
    private var orders: [BrokerOrder] { viewModel.orders(for: account.id, all: allOrders) }
    private var snapshots: [PortfolioSnapshot] { viewModel.snapshots(for: account.id, all: allSnapshots) }

    private var totalValue: Double { viewModel.totalValue(account: account, positions: positions) }
    private var totalValueEUR: Double {
        FinanceEngine.convertToEUR(totalValue, currency: account.currencyCode, rates: rates)
    }
    private var totalGain: Double { viewModel.totalGain(positions: positions) }
    private var totalGainPercent: Double { viewModel.totalGainPercent(positions: positions) }
    private var investedValue: Double { FinanceEngine.brokerPositionsValue(positions: positions) }
    private var periodReturn: Double {
        guard let first = snapshots.first, let last = snapshots.last, first.value > 0 else { return 0 }
        return (last.value - first.value) / first.value
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard
                Picker("Sección", selection: $viewModel.selectedTab) {
                    ForEach(BrokerTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)

                switch viewModel.selectedTab {
                case .positions:
                    positionsSection
                case .performance:
                    performanceSection
                case .orders:
                    ordersSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle(account.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if viewModel.selectedTab == .orders {
                        viewModel.resetNewOrderForm()
                        viewModel.showAddOrder = true
                    } else {
                        viewModel.resetNewPositionForm()
                        viewModel.showAddPosition = true
                    }
                } label: {
                    Label(
                        viewModel.selectedTab == .orders ? "Añadir orden" : "Añadir ticker",
                        systemImage: "plus"
                    )
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { viewModel.editingPricePosition != nil },
            set: { if !$0 { viewModel.editingPricePosition = nil } }
        )) {
            if let position = viewModel.editingPricePosition {
                PriceEditorSheet(
                    viewModel: viewModel,
                    position: position,
                    account: account,
                    positions: positions,
                    snapshots: snapshots
                )
            }
        }
        .sheet(isPresented: $viewModel.showAddPosition) {
            NewPositionSheet(
                viewModel: viewModel,
                account: account,
                positions: positions,
                snapshots: snapshots
            )
        }
        .sheet(isPresented: $viewModel.showAddOrder) {
            NewOrderSheet(viewModel: viewModel, account: account)
        }
        .confirmationDialog(
            "¿Eliminar orden?",
            isPresented: Binding(get: { viewModel.orderToDelete != nil }, set: { if !$0 { viewModel.orderToDelete = nil } }),
            titleVisibility: .visible
        ) {
            if let order = viewModel.orderToDelete {
                Button("Eliminar orden de \(order.ticker)", role: .destructive) {
                    viewModel.delete(order, context: context)
                    viewModel.orderToDelete = nil
                }
            }
            Button("Cancelar", role: .cancel) { viewModel.orderToDelete = nil }
        } message: {
            Text("La orden se quitará del registro. No modifica posiciones.")
        }
        .confirmationDialog(
            "¿Eliminar ticker?",
            isPresented: Binding(get: { viewModel.positionToDelete != nil }, set: { if !$0 { viewModel.positionToDelete = nil } }),
            titleVisibility: .visible
        ) {
            if let position = viewModel.positionToDelete {
                Button("Eliminar \(position.ticker)", role: .destructive) {
                    viewModel.delete(position, context: context, account: account, allPositions: allPositions, snapshots: snapshots)
                    viewModel.positionToDelete = nil
                }
            }
            Button("Cancelar", role: .cancel) { viewModel.positionToDelete = nil }
        } message: {
            Text("Se recalculará el saldo del broker y el rendimiento del mes actual.")
        }
    }

    // MARK: - Header

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("VALOR TOTAL DE LA CUENTA")
                    .font(.caption.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(Color.accentBlue.opacity(0.9))
                Spacer()
                Badge(text: "Calculado", color: Color.purple)
            }
            Text(totalValue.money(account.currencyCode))
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(Color.ink)
                .minimumScaleFactor(0.55)
                .lineLimit(1)
                .accessibilityIdentifier("brokerTotalValue")
            Text("≈ \(totalValueEUR.money("EUR")) · Posiciones + efectivo")
                .font(.subheadline)
                .foregroundStyle(Color.muted)
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Invertido")
                        .font(.caption2)
                        .foregroundStyle(Color.muted)
                    Text(investedValue.money(account.currencyCode))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.ink)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Efectivo")
                        .font(.caption2)
                        .foregroundStyle(Color.muted)
                    Text(account.cashBalance.money(account.currencyCode))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.ink)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Ganancia")
                        .font(.caption2)
                        .foregroundStyle(Color.muted)
                    Text(totalGain.signedMoney(account.currencyCode))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(totalGain >= 0 ? Color.accentGreen : Color.bad)
                }
                Text(totalGainPercent.percent())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(totalGain >= 0 ? Color.accentGreen : Color.bad)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background((totalGain >= 0 ? Color.accentGreen : Color.bad).opacity(0.14))
                    .clipShape(Capsule())
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Color.accentSoftBlue, Color.appCard], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.accentBlue.opacity(0.2), lineWidth: 1))
    }

    // MARK: - Positions

    private var positionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Posiciones", trailing: "\(positions.count)")
            if positions.isEmpty {
                EmptyStateView(
                    icon: "chart.line.uptrend.xyaxis",
                    title: "Sin posiciones",
                    message: "Añade un ticker con el botón + para empezar a construir la cartera."
                )
            } else {
                ForEach(positions) { position in
                    positionCard(position)
                }
            }
            Button {
                viewModel.resetNewPositionForm()
                viewModel.showAddPosition = true
            } label: {
                Label("Añadir ticker", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accentGreen)
        }
    }

    private func positionCard(_ position: BrokerPosition) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(position.ticker)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Color.ink)
                    if !position.companyName.isEmpty {
                        Text(position.companyName)
                            .font(.caption)
                            .foregroundStyle(Color.muted)
                    }
                }
                Spacer()
                Button {
                    viewModel.beginEditPrice(for: position)
                } label: {
                    HStack(spacing: 4) {
                        Text(position.currentPrice.money(account.currencyCode))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.ink)
                        Image(systemName: "pencil.circle.fill")
                            .foregroundStyle(Color.accentGreen)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.appBackground)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button(role: .destructive) {
                    viewModel.positionToDelete = position
                } label: {
                    Image(systemName: "trash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.bad)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 14) {
                metric("Acciones", position.shares.number(decimals: position.shares == position.shares.rounded() ? 0 : 2))
                metric("Coste medio", position.averageCost.money(account.currencyCode))
                metric("Valor", position.marketValue.money(account.currencyCode))
                Spacer()
            }

            HStack {
                Text("Ganancia/Pérdida")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                Spacer()
                Text(position.gainLoss.signedMoney(account.currencyCode))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(position.gainLoss >= 0 ? Color.accentGreen : Color.bad)
                Text(position.gainLossPercent.percent())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(position.gainLoss >= 0 ? Color.accentGreen : Color.bad)
            }
        }
        .appCard(padding: 14)
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.muted)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.ink)
        }
    }

    // MARK: - Performance

    private var performanceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Rendimiento", trailing: "6 meses")
            if snapshots.count < 2 {
                EmptyStateView(
                    icon: "chart.xyaxis.line",
                    title: "Sin histórico suficiente",
                    message: "Se necesita al menos un par de meses de valoración para dibujar la evolución."
                )
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Rentabilidad del periodo")
                                .font(.caption)
                                .foregroundStyle(Color.muted)
                            Text(periodReturn.signedPercent())
                                .font(.title3.weight(.bold))
                                .foregroundStyle(periodReturn >= 0 ? Color.accentGreen : Color.bad)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Valor actual")
                                .font(.caption)
                                .foregroundStyle(Color.muted)
                            Text(totalValue.money(account.currencyCode))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color.ink)
                        }
                    }

                    Chart {
                        ForEach(snapshots) { snapshot in
                            AreaMark(
                                x: .value("Mes", snapshot.date),
                                y: .value("Valor", snapshot.value)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.accentGreen.opacity(0.30), Color.accentGreen.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .interpolationMethod(.catmullRom)

                            LineMark(
                                x: .value("Mes", snapshot.date),
                                y: .value("Valor", snapshot.value)
                            )
                            .foregroundStyle(Color.accentGreen)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))
                            .interpolationMethod(.catmullRom)
                        }
                        ForEach(snapshots) { snapshot in
                            PointMark(
                                x: .value("Mes", snapshot.date),
                                y: .value("Valor", snapshot.value)
                            )
                            .foregroundStyle(Color.accentGreen)
                            .symbolSize(32)
                        }
                    }
                    .chartYScale(domain: yDomain)
                    .chartXAxis {
                        AxisMarks(values: snapshots.map(\.date)) { value in
                            AxisValueLabel {
                                if let date = value.as(Date.self) {
                                    Text(date.monthShortTitle)
                                        .font(.caption2)
                                        .foregroundStyle(Color.muted)
                                }
                            }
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
                    .frame(height: 220)
                }
                .appCard()

                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Histórico mensual", trailing: account.currencyCode)
                    ForEach(snapshots.reversed()) { snapshot in
                        HStack {
                            Text(snapshot.date.monthTitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Color.ink)
                            Spacer()
                            Text(snapshot.value.money(account.currencyCode))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.ink)
                                .monospacedDigit()
                        }
                        .padding(.vertical, 2)
                    }
                }
                .appCard()
            }
        }
    }

    private var yDomain: ClosedRange<Double> {
        let values = snapshots.map(\.value) + [totalValue]
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 1
        let padding = max((maxValue - minValue) * 0.15, 100)
        return max(minValue - padding, 0)...(maxValue + padding)
    }

    // MARK: - Orders

    private var ordersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Órdenes", trailing: "\(orders.count)")
            if orders.isEmpty {
                EmptyStateView(
                    icon: "doc.text",
                    title: "Sin órdenes",
                    message: "Añade una orden para llevar el registro de tus operaciones."
                )
            } else {
                ForEach(orders) { order in
                    HStack(spacing: 10) {
                        Image(systemName: order.side == .buy ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                            .font(.title3)
                            .foregroundStyle(order.side == .buy ? Color.accentGreen : Color.warn)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(order.ticker)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(Color.ink)
                                Badge(text: order.side.title, color: order.side == .buy ? Color.accentGreen : Color.warn)
                                Badge(text: order.status, color: order.status == "Ejecutada" ? Color.accentGreen : Color.warn)
                            }
                            Text("\(order.quantity.number(decimals: order.quantity == order.quantity.rounded() ? 0 : 2)) acc. × \(order.price.money(account.currencyCode))")
                                .font(.caption)
                                .foregroundStyle(Color.muted)
                            Text(order.date.shortDay)
                                .font(.caption2)
                                .foregroundStyle(Color.muted)
                        }
                        Spacer()
                        Text(order.total.money(account.currencyCode))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.ink)
                            .monospacedDigit()
                        Menu {
                            Button(role: .destructive) {
                                viewModel.orderToDelete = order
                            } label: {
                                Label("Eliminar", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.muted)
                                .frame(width: 24, height: 32)
                        }
                    }
                    .appCard(padding: 13)
                }
            }
            Button {
                viewModel.resetNewOrderForm()
                viewModel.showAddOrder = true
            } label: {
                Label("Añadir orden", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accentGreen)
            Text("Las órdenes son un registro manual informativo: no modifican posiciones ni saldos automáticamente.")
                .font(.caption2)
                .foregroundStyle(Color.muted)
        }
    }
}

// MARK: - New order sheet

struct NewOrderSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: BrokerPortfolioViewModel
    let account: Account

    var body: some View {
        NavigationStack {
            Form {
                Section("Nueva orden") {
                    TextField("Ticker (ej. VOO)", text: $viewModel.orderTicker)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    Picker("Lado", selection: $viewModel.orderSide) {
                        ForEach(OrderSide.allCases) { side in
                            Text(side.title).tag(side)
                        }
                    }
                    .pickerStyle(.segmented)
                    TextField("Cantidad", text: $viewModel.orderQuantity)
                        .keyboardType(.decimalPad)
                    TextField("Precio (\(account.currencyCode))", text: $viewModel.orderPrice)
                        .keyboardType(.decimalPad)
                    Picker("Estado", selection: $viewModel.orderStatus) {
                        Text("Ejecutada").tag("Ejecutada")
                        Text("Pendiente").tag("Pendiente")
                    }
                    if let error = viewModel.orderError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(Color.bad)
                    }
                }
                Section {
                    Text("La orden se guarda como registro manual. No modifica automáticamente las posiciones de la cartera.")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
            }
            .navigationTitle("Añadir orden")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        viewModel.showAddOrder = false
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        if viewModel.addOrder(context: context, account: account) {
                            dismiss()
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Price editor sheet

struct PriceEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: BrokerPortfolioViewModel
    let position: BrokerPosition
    let account: Account
    let positions: [BrokerPosition]
    let snapshots: [PortfolioSnapshot]

    var body: some View {
        NavigationStack {
            Form {
                Section("Editar precio actual") {
                    HStack {
                        Text(position.ticker)
                            .font(.headline)
                        Spacer()
                        Text(position.companyName)
                            .font(.caption)
                            .foregroundStyle(Color.muted)
                    }
                    TextField("Precio en \(account.currencyCode)", text: $viewModel.priceInput)
                        .keyboardType(.decimalPad)
                    if let error = viewModel.priceError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(Color.bad)
                    }
                }
                Section("Impacto") {
                    let parsed = CSVService.parseAmount(viewModel.priceInput)
                    row("Valor actual", position.marketValue.money(account.currencyCode))
                    row("Valor nuevo", ((parsed ?? position.currentPrice) * position.shares).money(account.currencyCode))
                    row("Nuevo saldo del broker", FinanceEngine.brokerTotalValue(
                        positions: positions.map { pos in
                            let copy = BrokerPosition(accountID: pos.accountID, ticker: pos.ticker, shares: pos.shares, averageCost: pos.averageCost, currentPrice: pos.id == position.id ? (parsed ?? pos.currentPrice) : pos.currentPrice)
                            return copy
                        },
                        cash: account.cashBalance
                    ).money(account.currencyCode))
                }
            }
            .navigationTitle("Precio de \(position.ticker)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        viewModel.editingPricePosition = nil
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        if viewModel.savePrice(context: context, account: account, allPositions: positions, snapshots: snapshots) {
                            dismiss()
                        }
                    }
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Color.muted)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
        .font(.subheadline)
    }
}

// MARK: - New position sheet

struct NewPositionSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: BrokerPortfolioViewModel
    let account: Account
    let positions: [BrokerPosition]
    let snapshots: [PortfolioSnapshot]

    var body: some View {
        NavigationStack {
            Form {
                Section("Nuevo ticker") {
                    TextField("Ticker (ej. NVDA)", text: $viewModel.newTicker)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("Empresa (opcional)", text: $viewModel.newCompany)
                    TextField("Acciones", text: $viewModel.newShares)
                        .keyboardType(.decimalPad)
                    TextField("Coste medio (\(account.currencyCode))", text: $viewModel.newCost)
                        .keyboardType(.decimalPad)
                    TextField("Precio actual (\(account.currencyCode))", text: $viewModel.newPrice)
                        .keyboardType(.decimalPad)
                    if let error = viewModel.addError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(Color.bad)
                    }
                }
                Section {
                    Text("Al guardar se recalcula el saldo del broker (posiciones + efectivo) y se actualiza el rendimiento del mes actual.")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
            }
            .navigationTitle("Añadir posición")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        viewModel.showAddPosition = false
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        if viewModel.addPosition(context: context, account: account, allPositions: positions, snapshots: snapshots) {
                            dismiss()
                        }
                    }
                }
            }
        }
    }
}

private extension Double {
    func signedPercent() -> String {
        let sign = self >= 0 ? "+" : "−"
        return sign + abs(self).percent()
    }
}
