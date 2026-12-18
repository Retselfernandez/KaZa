import SwiftUI

struct CSVImportPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var drafts: [CSVTransactionDraft]
    let fileName: String
    let accounts: [Account]
    @Binding var selectedAccountID: UUID?
    @Binding var adjustBalance: Bool
    var showAccountPicker: Bool = true
    let onImport: () -> Void
    let onCancel: () -> Void

    private var selectedDrafts: [CSVTransactionDraft] {
        drafts.filter { $0.selected && !$0.isDuplicate }
    }

    private var totalExpenses: Double {
        selectedDrafts.filter { $0.amount < 0 }.reduce(0) { $0 + abs($1.amount) }
    }

    private var totalIncome: Double {
        selectedDrafts.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount }
    }

    private var duplicateCount: Int {
        drafts.filter { $0.isDuplicate }.count
    }

    private var bankAccounts: [Account] {
        accounts.filter { !$0.isBroker }.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    if showAccountPicker {
                        HStack {
                            Text("Cuenta destino")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.ink)
                            Spacer()
                            Picker("Cuenta destino", selection: $selectedAccountID) {
                                ForEach(bankAccounts) { account in
                                    Text("\(GeoInfo.flag(account.countryCode)) \(account.name)")
                                        .tag(Optional(account.id))
                                }
                            }
                            .tint(Color.accentGreen)
                        }
                    }
                    Text(fileName)
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                        .lineLimit(1)
                    HStack(spacing: 10) {
                        miniTotal(title: "Gastos", value: totalExpenses.money(), color: Color.bad)
                        miniTotal(title: "Ingresos", value: totalIncome.money(), color: Color.accentGreen)
                        miniTotal(title: "Seleccionados", value: "\(selectedDrafts.count)", color: Color.ink)
                    }
                    if duplicateCount > 0 {
                        Label(
                            duplicateCount == 1 ? "1 posible duplicado desmarcado" : "\(duplicateCount) posibles duplicados desmarcados",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.warn)
                    }
                    Toggle(isOn: $adjustBalance) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Actualizar saldo de la cuenta")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.ink)
                            Text("Suma el importe neto importado al saldo actual. Desactívalo si el saldo ya incluye estos movimientos.")
                                .font(.caption2)
                                .foregroundStyle(Color.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .tint(Color.accentGreen)
                    Text("Toca el importe de una fila para invertir su signo (gasto ↔ ingreso).")
                        .font(.caption2)
                        .foregroundStyle(Color.muted)
                }
                .padding(16)
                .background(Color.appBackground)

                if drafts.isEmpty {
                    Text("No hay movimientos para importar.")
                        .font(.subheadline)
                        .foregroundStyle(Color.muted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach($drafts) { $draft in
                            HStack(spacing: 10) {
                                Toggle("", isOn: $draft.selected)
                                    .labelsHidden()
                                    .tint(Color.accentGreen)
                                    .disabled(draft.isDuplicate)
                                    .opacity(draft.isDuplicate ? 0.35 : 1)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(draft.concept)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.ink)
                                        .lineLimit(1)
                                    HStack(spacing: 5) {
                                        Text(draft.date.shortDay)
                                        Text("·")
                                        Text(draft.category)
                                        if draft.isDuplicate {
                                            Text("DUPLICADO")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(Color.warn)
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(draft.isDuplicate ? Color.warn : Color.muted)
                                    .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Button {
                                    guard !draft.isDuplicate else { return }
                                    $draft.wrappedValue.amount = -$draft.wrappedValue.amount
                                } label: {
                                    Text(draft.amount.signedMoney())
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(draft.amount >= 0 ? Color.accentGreen : Color.ink)
                                        .monospacedDigit()
                                        .lineLimit(1)
                                        .padding(.vertical, 6)
                                        .padding(.horizontal, 4)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(draft.isDuplicate)
                                .accessibilityLabel("Importe \(draft.amount.signedMoney())")
                                .accessibilityHint("Toca para invertir el signo del importe")
                            }
                            .listRowBackground(Color.appCard)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(Color.appBackground)
                }
            }
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Vista previa del extracto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        onCancel()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selectedDrafts.isEmpty ? "Importar" : "Importar (\(selectedDrafts.count))") {
                        onImport()
                        dismiss()
                    }
                    .disabled(selectedDrafts.isEmpty || (showAccountPicker && selectedAccountID == nil))
                }
            }
        }
    }

    private func miniTotal(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color.muted)
            Text(value)
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.line, lineWidth: 1))
    }
}
