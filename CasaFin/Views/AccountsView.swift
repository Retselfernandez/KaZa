import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct AccountsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query private var transactions: [BankTransaction]
    @Query private var positions: [BrokerPosition]
    @Query private var orders: [BrokerOrder]
    @Query private var snapshots: [PortfolioSnapshot]
    @Query private var rates: [CurrencyRate]

    @State private var viewModel = AccountsViewModel()
    @State private var showFileImporter = false

    private var filtered: [Account] {
        viewModel.filteredAccounts(accounts)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    countryFilter
                    if filtered.isEmpty {
                        EmptyStateView(
                            icon: "building.columns",
                            title: "Sin cuentas en este país",
                            message: "Cambia el filtro o añade una cuenta nueva con el botón +."
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(filtered) { account in
                                AccountCardRow(
                                    account: account,
                                    positions: positions,
                                    rates: rates,
                                    onEdit: { viewModel.startEdit(account) },
                                    onDelete: { viewModel.accountToDelete = account }
                                )
                            }
                        }
                    }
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
            .navigationTitle("Cuentas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showFileImporter = true
                        } label: {
                            Label("Importar movimientos (CSV, PDF, XLSX)", systemImage: "square.and.arrow.down")
                        }
                        Button {
                            viewModel.prepareAccountsExport(accounts: accounts, positions: positions, rates: rates)
                        } label: {
                            Label("Exportar cuentas (CSV)", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            viewModel.prepareTransactionsExport(transactions: transactions, accounts: accounts)
                        } label: {
                            Label("Exportar movimientos (CSV)", systemImage: "square.and.arrow.up")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }

                    Button {
                        viewModel.startNewAccount()
                    } label: {
                        Label("Nueva cuenta", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $viewModel.showEditor) {
                AccountEditorView(account: viewModel.editingAccount)
            }
            .sheet(isPresented: $viewModel.showImportPreview) {
                CSVImportPreviewSheet(
                    drafts: $viewModel.importDrafts,
                    fileName: viewModel.importFileName,
                    accounts: accounts,
                    selectedAccountID: $viewModel.selectedImportAccountID,
                    adjustBalance: $viewModel.adjustImportedBalance,
                    showAccountPicker: true,
                    onImport: {
                        let count = viewModel.confirmImport(accounts: accounts, context: context)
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
                            await viewModel.loadImportFile(url: url, accounts: accounts, existingTransactions: transactions)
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
            .confirmationDialog(
                "¿Eliminar cuenta?",
                isPresented: Binding(get: { viewModel.accountToDelete != nil }, set: { if !$0 { viewModel.accountToDelete = nil } }),
                titleVisibility: .visible
            ) {
                if let account = viewModel.accountToDelete {
                    Button("Eliminar \(account.name)", role: .destructive) {
                        viewModel.delete(account, context: context, transactions: transactions, positions: positions, orders: orders, snapshots: snapshots)
                        viewModel.accountToDelete = nil
                    }
                }
                Button("Cancelar", role: .cancel) { viewModel.accountToDelete = nil }
            } message: {
                Text("Se eliminarán también sus movimientos, posiciones, órdenes e historial.")
            }
        }
    }

    private var countryFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.countries, id: \.self) { country in
                    FilterChip(
                        title: country == "Todos" ? "Todos" : "\(GeoInfo.flag(country)) \(country)",
                        isSelected: viewModel.selectedCountry == country
                    ) {
                        viewModel.selectedCountry = country
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct AccountCardRow: View {
    let account: Account
    let positions: [BrokerPosition]
    let rates: [CurrencyRate]
    let onEdit: () -> Void
    let onDelete: () -> Void

    private var nativeValue: Double {
        FinanceEngine.accountNativeValue(account, positions: positions)
    }

    private var eurValue: Double {
        FinanceEngine.accountValueEUR(account, positions: positions, rates: rates)
    }

    private var destination: some View {
        Group {
            if account.isBroker {
                BrokerPortfolioView(account: account)
            } else {
                BankAccountDetailView(account: account)
            }
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            NavigationLink {
                destination
            } label: {
                HStack(spacing: 12) {
                    Text(GeoInfo.flag(account.countryCode))
                        .font(.title3)
                        .frame(width: 42, height: 42)
                        .background(Color.appBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(account.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ink)
                            .lineLimit(1)
                        HStack(spacing: 5) {
                            Text(account.type.title)
                            Text("·")
                            Text(account.countryCode)
                            if account.isBroker {
                                Badge(text: "Calculado", color: Color.purple)
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(nativeValue.money(account.currencyCode))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(nativeValue < 0 ? Color.bad : Color.ink)
                            .monospacedDigit()
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        if FinanceEngine.normalizedCurrency(account.currencyCode) != "EUR" {
                            Text("≈ \(eurValue.money("EUR"))")
                                .font(.caption2)
                                .foregroundStyle(Color.muted)
                                .monospacedDigit()
                        } else {
                            Text(account.type == .broker ? "≈ \(eurValue.money("EUR"))" : account.currencyCode)
                                .font(.caption2)
                                .foregroundStyle(Color.muted)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button {
                    onEdit()
                } label: {
                    Label("Editar", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Eliminar", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.muted)
                    .frame(width: 30, height: 36)
            }
        }
        .appCard(padding: 13)
    }
}

struct AccountEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let existing: Account?

    @State private var name: String
    @State private var countryCode: String
    @State private var type: AccountType
    @State private var currencyCode: String
    @State private var balanceText: String
    @State private var cashText: String

    private let countryCodes = ["ES", "CL", "VE", "US"]
    private let currencyCodes = ["EUR", "USD", "CLP", "VES"]

    init(account: Account?) {
        self.existing = account
        _name = State(initialValue: account?.name ?? "")
        _countryCode = State(initialValue: account?.countryCode ?? "ES")
        _type = State(initialValue: account?.type ?? .checking)
        _currencyCode = State(initialValue: account?.currencyCode ?? "EUR")
        _balanceText = State(initialValue: account.map { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), $0.balance) } ?? "")
        _cashText = State(initialValue: account.map { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), $0.cashBalance) } ?? "0")
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedBalance != nil
    }

    private var parsedBalance: Double? {
        if type == .broker {
            return CSVService.parseAmount(cashText) ?? 0
        }
        return CSVService.parseAmount(balanceText)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Cuenta") {
                    TextField("Nombre (ej. Cuenta Nórdica)", text: $name)
                    Picker("País", selection: $countryCode) {
                        ForEach(countryCodes, id: \.self) { code in
                            Text("\(GeoInfo.flag(code)) \(GeoInfo.countryName(code)) (\(code))").tag(code)
                        }
                    }
                    Picker("Tipo", selection: $type) {
                        ForEach(AccountType.allCases) { value in
                            Text(value.title).tag(value)
                        }
                    }
                    Picker("Moneda", selection: $currencyCode) {
                        ForEach(currencyCodes, id: \.self) { code in
                            Text("\(code) · \(GeoInfo.currencyName(code))").tag(code)
                        }
                    }
                }

                Section(type == .broker ? "Efectivo del broker" : "Saldo") {
                    if type == .broker {
                        TextField("Efectivo disponible", text: $cashText)
                            .keyboardType(.decimalPad)
                        Text("El saldo total se calcula automáticamente como posiciones + efectivo disponible.")
                            .font(.caption)
                            .foregroundStyle(Color.muted)
                    } else {
                        TextField("Saldo actual (puede ser negativo)", text: $balanceText)
                            .keyboardType(.numbersAndPunctuation)
                        Text("Los saldos de tarjetas o préstamos pueden ser negativos.")
                            .font(.caption)
                            .foregroundStyle(Color.muted)
                    }
                }
            }
            .navigationTitle(existing == nil ? "Nueva cuenta" : "Editar cuenta")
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
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cash = type == .broker ? (CSVService.parseAmount(cashText) ?? 0) : 0
        if let existing {
            existing.name = cleanName
            existing.countryCode = countryCode
            existing.type = type
            existing.currencyCode = currencyCode
            existing.cashBalance = cash
            if type != .broker {
                existing.balance = CSVService.parseAmount(balanceText) ?? existing.balance
            } else if existing.balance == 0 {
                existing.balance = cash
            }
        } else {
            let balance = type == .broker ? cash : (CSVService.parseAmount(balanceText) ?? 0)
            let existingAccounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
            let nextOrder = (existingAccounts.map(\.sortOrder).max() ?? -1) + 1
            let account = Account(
                name: cleanName,
                countryCode: countryCode,
                type: type,
                currencyCode: currencyCode,
                balance: balance,
                cashBalance: cash,
                sortOrder: nextOrder
            )
            context.insert(account)
        }
        try? context.save()
        dismiss()
    }
}
