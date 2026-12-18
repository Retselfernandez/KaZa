import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct BankAccountDetailView: View {
    @Environment(\.modelContext) private var context
    let account: Account

    @Query(sort: \BankTransaction.date, order: .reverse) private var transactions: [BankTransaction]
    @Query private var rates: [CurrencyRate]

    @State private var viewModel = BankAccountDetailViewModel()
    @State private var showEditor = false
    @State private var editorTransaction: BankTransaction?
    @State private var showFileImporter = false

    private var months: [Date] {
        viewModel.availableMonths(for: account.id, transactions: transactions)
    }

    private var monthTransactions: [BankTransaction] {
        viewModel.transactions(in: viewModel.selectedMonth, accountID: account.id, all: transactions)
    }

    private var income: Double { viewModel.income(for: monthTransactions) }
    private var expenses: Double { viewModel.expenses(for: monthTransactions) }
    private var net: Double { viewModel.net(for: monthTransactions) }
    private var isNonEUR: Bool { FinanceEngine.normalizedCurrency(account.currencyCode) != "EUR" }

    private func eur(_ native: Double) -> Double {
        FinanceEngine.convertToEUR(native, currency: account.currencyCode, rates: rates)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                monthSelector
                netCard
                HStack(spacing: 12) {
                    StatCard(
                        title: "Ingresos",
                        value: income.money(account.currencyCode),
                        subtitle: isNonEUR ? "≈ \(eur(income).money("EUR"))" : "Entradas del mes",
                        icon: "arrow.down.left",
                        tint: Color.accentGreen
                    )
                    StatCard(
                        title: "Gastos",
                        value: expenses.money(account.currencyCode),
                        subtitle: isNonEUR ? "≈ \(eur(expenses).money("EUR"))" : "Salidas del mes",
                        icon: "arrow.up.right",
                        tint: Color.bad
                    )
                }
                categoryCard
                movementsCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .overlay {
            if viewModel.importLoading {
                ImportLoadingOverlay()
            }
        }
        .navigationTitle(account.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.selectLatestIfNeeded(accountID: account.id, transactions: transactions)
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    showFileImporter = true
                } label: {
                    Label("Importar extracto (CSV, PDF, XLSX)", systemImage: "square.and.arrow.down")
                }
                Button {
                    viewModel.prepareExport(account: account, transactions: transactions)
                } label: {
                    Label("Exportar CSV", systemImage: "square.and.arrow.up")
                }
                Button {
                    editorTransaction = nil
                    showEditor = true
                } label: {
                    Label("Nuevo movimiento", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showEditor) {
            BankTransactionEditorView(
                account: account,
                existing: editorTransaction,
                defaultDate: defaultDateForNew()
            )
        }
        .sheet(isPresented: $viewModel.showImportPreview) {
            CSVImportPreviewSheet(
                drafts: $viewModel.importDrafts,
                fileName: viewModel.importFileName,
                accounts: [account],
                selectedAccountID: .constant(account.id),
                adjustBalance: $viewModel.adjustImportedBalance,
                showAccountPicker: false,
                onImport: {
                    let count = viewModel.confirmImport(account: account, context: context)
                    viewModel.alertMessage = "\(count) movimiento\(count == 1 ? "" : "s") importado\(count == 1 ? "" : "s")"
                },
                onCancel: {
                    viewModel.importDrafts = []
                }
            )
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: StatementImportService.allowedContentTypes,
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    Task {
                        await viewModel.loadImportFile(url: url, accountID: account.id, existingTransactions: transactions)
                    }
                }
            case .failure(let error):
                viewModel.alertMessage = error.localizedDescription
            }
        }
        .fileExporter(
            isPresented: $viewModel.showExporter,
            document: viewModel.exportDocument,
            contentType: .commaSeparatedText,
            defaultFilename: viewModel.exportFilename
        ) { result in
            if case .failure(let error) = result {
                viewModel.alertMessage = error.localizedDescription
            }
        }
        .alert("Aviso", isPresented: Binding(get: { viewModel.alertMessage != nil }, set: { if !$0 { viewModel.alertMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.alertMessage ?? "")
        }
    }

    private func defaultDateForNew() -> Date {
        let calendar = Calendar.current
        let now = Date()
        if calendar.isDate(viewModel.selectedMonth, equalTo: now, toGranularity: .month) {
            return now
        }
        return viewModel.selectedMonth
    }

    // MARK: - Month selector

    private var monthSelector: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .foregroundStyle(Color.accentGreen)
                Text("Mes")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
            }
            Spacer()
            Menu {
                ForEach(months, id: \.self) { month in
                    Button {
                        viewModel.selectedMonth = month
                    } label: {
                        if Calendar.current.isDate(month, equalTo: viewModel.selectedMonth, toGranularity: .month) {
                            Label(month.monthTitle, systemImage: "checkmark")
                        } else {
                            Text(month.monthTitle)
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(viewModel.selectedMonth.monthTitle)
                        .font(.subheadline.weight(.bold))
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(Color.accentGreen)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.accentSoft)
                .clipShape(Capsule())
            }
            .disabled(months.count <= 1)
        }
        .appCard(padding: 13)
    }

    // MARK: - Net card

    private var netCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("FLUJO NETO DEL MES")
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle((net >= 0 ? Color.accentGreen : Color.bad).opacity(0.9))
            Text(net.signedMoney(account.currencyCode))
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(net >= 0 ? Color.accentGreen : Color.bad)
                .minimumScaleFactor(0.55)
                .lineLimit(1)
            if isNonEUR {
                Text("≈ \(net.signedMoney("EUR"))")
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)
            }
            Text("\(account.type.title) · \(account.currencyCode) · \(GeoInfo.flag(account.countryCode)) \(GeoInfo.countryName(account.countryCode))")
                .font(.caption)
                .foregroundStyle(Color.muted)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(net >= 0 ? Color.accentSoft : Color.badSoft)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Category breakdown

    private var categoryCard: some View {
        let breakdown = viewModel.categoryBreakdown(for: monthTransactions)
        let maxAmount = breakdown.map(\.amount).max() ?? 1
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Desglose por categoría", trailing: expenses.money(account.currencyCode))
            if breakdown.isEmpty {
                Text("No hay gastos registrados en \(viewModel.selectedMonth.monthTitle.lowercased()).")
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)
            } else {
                ForEach(breakdown, id: \.category) { item in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Image(systemName: CategoryCatalog.icon(for: item.category))
                                .font(.caption)
                                .foregroundStyle(Color.accentBlue)
                                .frame(width: 16)
                            Text(item.category)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Color.ink)
                            Spacer()
                            Text(item.amount.money(account.currencyCode))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.ink)
                                .monospacedDigit()
                            Text(expenses > 0 ? (item.amount / expenses).percent(0) : "0 %")
                                .font(.caption2)
                                .foregroundStyle(Color.muted)
                                .frame(width: 40, alignment: .trailing)
                        }
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Color.appBackground)
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Color.accentBlue.opacity(0.75))
                                    .frame(width: max(proxy.size.width * (item.amount / maxAmount), 4))
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
        }
        .appCard()
    }

    // MARK: - Movements list

    private var movementsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Movimientos", trailing: "\(monthTransactions.count)")
            if monthTransactions.isEmpty {
                VStack(spacing: 8) {
                    Text("Sin movimientos en este mes")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.ink)
                    Text("Añade uno con + o importa un CSV.")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
            } else {
                VStack(spacing: 8) {
                    ForEach(monthTransactions) { tx in
                        HStack(spacing: 8) {
                            Button {
                                editorTransaction = tx
                                showEditor = true
                            } label: {
                                transactionRow(tx)
                            }
                            .buttonStyle(.plain)

                            Menu {
                                Button {
                                    editorTransaction = tx
                                    showEditor = true
                                } label: {
                                    Label("Editar", systemImage: "pencil")
                                }
                                Button(role: .destructive) {
                                    viewModel.transactionToDelete = tx
                                } label: {
                                    Label("Eliminar", systemImage: "trash")
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.muted)
                                    .frame(width: 26, height: 36)
                            }
                        }
                        .padding(11)
                        .background(Color.appBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                }
            }
        }
        .appCard()
        .confirmationDialog(
            "¿Eliminar movimiento?",
            isPresented: Binding(get: { viewModel.transactionToDelete != nil }, set: { if !$0 { viewModel.transactionToDelete = nil } }),
            titleVisibility: .visible
        ) {
            if let tx = viewModel.transactionToDelete {
                Button("Eliminar \(tx.concept)", role: .destructive) {
                    viewModel.delete(tx, account: account, context: context)
                    viewModel.transactionToDelete = nil
                }
            }
            Button("Cancelar", role: .cancel) { viewModel.transactionToDelete = nil }
        } message: {
            Text("Esta acción no se puede deshacer.")
        }
    }

    private func transactionRow(_ tx: BankTransaction) -> some View {
        HStack(spacing: 10) {
            CategoryIcon(category: tx.category, tint: tx.amount >= 0 ? Color.accentGreen : Color.accentBlue, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(tx.concept)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(tx.date.shortDay)
                    Text("·")
                    Text(tx.category)
                    if tx.isFixed {
                        Text("Fijo")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.warn)
                    }
                }
                .font(.caption)
                .foregroundStyle(Color.muted)
                .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(tx.amount.signedMoney(account.currencyCode))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(tx.amount >= 0 ? Color.accentGreen : Color.ink)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .contentShape(Rectangle())
    }
}
