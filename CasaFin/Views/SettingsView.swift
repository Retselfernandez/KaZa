import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Member.sortOrder) private var members: [Member]
    @Query private var goals: [SavingsGoal]
    @Query private var rates: [CurrencyRate]

    @State private var viewModel = SettingsViewModel()
    @AppStorage("themeMode") private var themeModeRaw = ThemeMode.system.rawValue

    private var sortedMembers: [Member] { members.sorted { $0.sortOrder < $1.sortOrder } }
    private var split: (a: Double, b: Double) { FinanceEngine.salarySplit(members: sortedMembers) }
    private var totalIncome: Double { FinanceEngine.totalMonthlyIncome(members: sortedMembers) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    KaZaBrandHeader(height: 48, alignment: .center)
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                Section {
                    ForEach(Array(sortedMembers.enumerated()), id: \.element.id) { index, member in
                        MemberSettingsRow(
                            member: member,
                            share: index == 0 ? split.a : split.b
                        )
                    }
                } header: {
                    Text("Sueldos base")
                } footer: {
                    Text("Total: \(totalIncome.money("EUR"))/mes · Reparto \(sortedMembers.first?.name ?? "A") \(split.a.percent()) / \(sortedMembers.dropFirst().first?.name ?? "B") \(split.b.percent()). Se actualiza automáticamente.")
                }

                Section("Meta de ahorro") {
                    if let goal = goals.first {
                        GoalSettingsRow(goal: goal)
                    } else {
                        Text("Sin meta configurada")
                            .font(.caption)
                            .foregroundStyle(Color.muted)
                    }
                }

                Section {
                    ForEach(viewModel.sortedRates(rates)) { rate in
                        RateSettingsRow(rate: rate)
                    }
                    Button {
                        Task { await viewModel.refreshRates(context: context, rates: rates) }
                    } label: {
                        HStack {
                            if viewModel.isRefreshingRates {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text(viewModel.isRefreshingRates ? "Actualizando tasas…" : "Actualizar tasas en vivo")
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(Color.accentGreen)
                    }
                    .disabled(viewModel.isRefreshingRates)

                    if let message = viewModel.refreshMessage {
                        Label(message, systemImage: viewModel.lastSource == .fallback ? "wifi.slash" : "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(viewModel.lastSource == .fallback ? Color.warn : Color.accentGreen)
                    }
                } header: {
                    Text("Tasas de cambio (base EUR)")
                } footer: {
                    Text("Las tasas se consultan en vivo; si no hay conexión se usan las tasas locales de respaldo. Las marcadas como manuales no se sobrescriben. VES se marca como volátil: puedes fijar su valor manualmente.")
                }

                Section("Apariencia") {
                    Picker("Tema", selection: $themeModeRaw) {
                        ForEach(ThemeMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("«Sistema» sigue automáticamente el ajuste claro/oscuro del iPhone. También puedes forzar Claro u Oscuro.")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }

                Section("Acerca de") {
                    NavigationLink {
                        AboutView()
                    } label: {
                        HStack(spacing: 12) {
                            Image("KaZaAppIcon")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 34, height: 34)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Acerca de KaZa")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.ink)
                                Text("Descripción y créditos")
                                    .font(.caption)
                                    .foregroundStyle(Color.muted)
                            }
                        }
                    }
                }

                Section {
                    Button {
                        viewModel.prepareBackup(context: context)
                    } label: {
                        Label("Exportar copia de seguridad (JSON)", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentGreen)
                    }
                    Button {
                        viewModel.showImporter = true
                    } label: {
                        Label("Importar copia de seguridad", systemImage: "square.and.arrow.down")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentBlue)
                    }
                    Button {
                        viewModel.showDemoConfirmation = true
                    } label: {
                        Label("Cargar datos de demostración", systemImage: "sparkles")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.purple)
                    }
                    Button(role: .destructive) {
                        viewModel.showDeleteAllConfirmation = true
                    } label: {
                        Label("Borrar todos los datos", systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                    }
                    HStack(spacing: 10) {
                        Image(systemName: "lock.iphone")
                            .foregroundStyle(Color.accentBlue)
                        Text("Datos guardados solo en este dispositivo · SwiftData local, preparado para CloudKit/CKShare en una fase futura.")
                            .font(.caption)
                            .foregroundStyle(Color.muted)
                    }
                } header: {
                    Text("Datos y copia de seguridad")
                } footer: {
                    Text("KaZa no pide credenciales bancarias. Los extractos CSV, PDF y Excel se procesan en el propio iPhone. Exporta una copia periódicamente para no perder tus datos si cambias de dispositivo.")
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog(
                "¿Cargar datos de demostración?",
                isPresented: $viewModel.showDemoConfirmation,
                titleVisibility: .visible
            ) {
                Button("Cargar demostración", role: .destructive) {
                    viewModel.loadDemo(context: context)
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se reemplazarán tus datos actuales por un hogar ficticio de ejemplo (Alex y Sam). Podrás borrarlo cuando quieras.")
            }
            .confirmationDialog(
                "¿Borrar todos los datos?",
                isPresented: $viewModel.showDeleteAllConfirmation,
                titleVisibility: .visible
            ) {
                Button("Borrar todo", role: .destructive) {
                    viewModel.deleteAllData(context: context)
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se eliminarán cuentas, movimientos, inversiones, gastos, compras y ajustes. Esta acción no se puede deshacer. Exporta antes una copia si la necesitas.")
            }
            .confirmationDialog(
                "Restaurar copia de seguridad",
                isPresented: $viewModel.showRestoreConfirmation,
                titleVisibility: .visible
            ) {
                Button("Restaurar y reemplazar datos", role: .destructive) {
                    viewModel.restorePendingBackup(context: context)
                }
                Button("Cancelar", role: .cancel) {
                    viewModel.pendingBackup = nil
                    viewModel.pendingBackupSummary = nil
                }
            } message: {
                Text("Se reemplazarán todos los datos actuales por la copia:\n\(viewModel.pendingBackupSummary ?? "")")
            }
            .alert(
                "Aviso",
                isPresented: Binding(get: { viewModel.alertMessage != nil }, set: { if !$0 { viewModel.alertMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.alertMessage ?? "")
            }
            .fileExporter(
                isPresented: $viewModel.showExporter,
                document: viewModel.backupDocument,
                contentType: .json,
                defaultFilename: viewModel.backupFilename
            ) { result in
                if case .failure(let error) = result {
                    viewModel.alertMessage = error.localizedDescription
                }
            }
            .fileImporter(
                isPresented: $viewModel.showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first { viewModel.loadBackupFile(url: url) }
                case .failure(let error):
                    viewModel.alertMessage = error.localizedDescription
                }
            }
            .onDisappear {
                try? context.save()
            }
        }
    }
}

struct MemberSettingsRow: View {
    @Environment(\.modelContext) private var context
    @Bindable var member: Member
    let share: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(hex: member.colorHex))
                    .frame(width: 10, height: 10)
                TextField("Nombre", text: $member.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                Spacer()
                Text(share.percent())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.accentGreen)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentSoft)
                    .clipShape(Capsule())
            }
            HStack {
                Text("Ingreso mensual")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                Spacer()
                TextField("0", value: $member.monthlyIncome, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 110)
                Text("€")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.muted)
            }
        }
        .padding(.vertical, 2)
        .onDisappear { try? context.save() }
    }
}

struct GoalSettingsRow: View {
    @Bindable var goal: SavingsGoal

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Nombre de la meta", text: $goal.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
            HStack {
                Text("Objetivo")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                Spacer()
                TextField("12000", value: $goal.targetAmount, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.subheadline.weight(.bold))
                    .frame(width: 110)
                Text("€").font(.caption.weight(.semibold)).foregroundStyle(Color.muted)
            }
            HStack {
                Text("Ahorrado")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                Spacer()
                TextField("3450", value: $goal.currentAmount, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(.subheadline.weight(.bold))
                    .frame(width: 110)
                Text("€").font(.caption.weight(.semibold)).foregroundStyle(Color.muted)
            }
            ProgressView(value: goal.progress)
                .tint(Color.accentGreen)
            HStack {
                Text("Progreso \(goal.progress.percent(1))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentGreen)
                Spacer()
                Text("Faltan \(goal.remaining.money("EUR"))")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
            }
        }
        .padding(.vertical, 2)
    }
}

struct RateSettingsRow: View {
    @Bindable var rate: CurrencyRate

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(rate.code.uppercased())
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.ink)
                Text(rate.displayName)
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                    .lineLimit(1)
                Spacer()
                if rate.isVolatile {
                    Badge(text: "Volátil", color: Color.warn)
                }
                if rate.isManual {
                    Badge(text: "Manual", color: Color.purple)
                }
            }
            HStack {
                Text("1 EUR =")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                if rate.isManual {
                    TextField("Tasa", value: $rate.rate, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.ink)
                        .frame(width: 120)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.accentGreen.opacity(0.4), lineWidth: 1))
                } else {
                    Text(rate.rate.number(decimals: rate.code.uppercased() == "VES" ? 2 : 4))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.ink)
                    Spacer()
                }
                Text(rate.code.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.muted)
            }
            Toggle(isOn: $rate.isManual) {
                Text(rate.isManual ? "Ajuste manual activado (no se actualiza en vivo)" : "Actualización automática")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
            }
            .tint(Color.accentGreen)

            if rate.isVolatile {
                Text("El bolívar es volátil. Si lo activas como manual, su valor se conserva al pulsar «Actualizar tasas».")
                    .font(.caption2)
                    .foregroundStyle(Color.warn)
            }
        }
        .padding(.vertical, 2)
    }
}
