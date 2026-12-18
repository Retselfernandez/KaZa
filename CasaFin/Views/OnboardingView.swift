import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @State private var showSetup = false
    @State private var showDemoConfirmation = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    KaZaBrandHeader(height: 64, alignment: .center)
                        .padding(.top, 14)

                    VStack(spacing: 8) {
                        Text("Tu hogar financiero global")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Color.ink)
                            .multilineTextAlignment(.center)
                        Text("Cuentas, gastos, inversiones y metas de ahorro en varias monedas, con reparto proporcional según los ingresos de cada persona.")
                            .font(.subheadline)
                            .foregroundStyle(Color.muted)
                            .multilineTextAlignment(.center)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Qué puedes hacer")
                        onboardingRow(icon: "building.columns.fill", tint: Color.accentGreen, title: "Cuentas multidivisa", detail: "Bancos, crédito y broker en ES, CL, VE y US.")
                        onboardingRow(icon: "chart.pie.fill", tint: Color.accentBlue, title: "Reparto proporcional", detail: "Calcula la parte de cada persona según su sueldo.")
                        onboardingRow(icon: "square.and.arrow.down.fill", tint: Color.warn, title: "Importa extractos CSV, PDF o XLSX", detail: "Vista previa, categorías, duplicados y ajuste de saldo.")
                        onboardingRow(icon: "bag.fill", tint: Color.purple, title: "Simulador de compras", detail: "Cuotas y flujo de caja proyectado a 12 meses.")
                    }
                    .appCard()

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock.iphone")
                            .font(.headline)
                            .foregroundStyle(Color.accentGreen)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Privacidad primero")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.ink)
                            Text("KaZa es local-first: tus datos se guardan en este iPhone. No pide credenciales bancarias ni sube tus movimientos a ningún servidor.")
                                .font(.caption)
                                .foregroundStyle(Color.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.accentGreen.opacity(0.2), lineWidth: 1))

                    VStack(spacing: 10) {
                        Button {
                            showSetup = true
                        } label: {
                            Label("Crear mi hogar", systemImage: "house.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.accentGreen)
                        .accessibilityIdentifier("onboardingCreateHousehold")

                        Button {
                            showDemoConfirmation = true
                        } label: {
                            Label("Probar con datos de demostración", systemImage: "sparkles")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                        }
                        .buttonStyle(.bordered)
                        .tint(Color.accentGreen)
                        .accessibilityIdentifier("onboardingLoadDemo")
                    }
                    .padding(.top, 4)

                    Text("Los datos de demostración son ficticios y puedes borrarlos cuando quieras.")
                        .font(.caption2)
                        .foregroundStyle(Color.muted)
                        .multilineTextAlignment(.center)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .fullScreenCover(isPresented: $showSetup) {
                HouseholdSetupView()
            }
            .confirmationDialog(
                "Cargar datos de demostración",
                isPresented: $showDemoConfirmation,
                titleVisibility: .visible
            ) {
                Button("Cargar demostración") {
                    AppDataService.loadDemo(context: context)
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se crearán cuentas, movimientos y un broker ficticios para que puedas explorar la app. Podrás borrarlos desde Ajustes.")
            }
        }
    }

    private func onboardingRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.13))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Color.muted)
            }
            Spacer(minLength: 0)
        }
    }
}

struct HouseholdSetupView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var nameA = ""
    @State private var incomeAText = ""
    @State private var nameB = ""
    @State private var incomeBText = ""
    @State private var goalName = ""
    @State private var goalTargetText = ""
    @State private var goalCurrentText = ""
    @State private var errorMessage: String?

    private var parsedIncomeA: Double? {
        let trimmed = incomeAText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return 0 }
        guard let value = CSVService.parseAmount(trimmed), value >= 0 else { return nil }
        return value
    }

    private var parsedIncomeB: Double? {
        let trimmed = incomeBText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return 0 }
        guard let value = CSVService.parseAmount(trimmed), value >= 0 else { return nil }
        return value
    }

    private var hasSecondMember: Bool {
        !nameB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var parsedGoalTarget: Double? {
        let trimmed = goalTargetText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return 0 }
        guard let value = CSVService.parseAmount(trimmed), value >= 0 else { return nil }
        return value
    }

    private var parsedGoalCurrent: Double? {
        let trimmed = goalCurrentText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return 0 }
        guard let value = CSVService.parseAmount(trimmed), value >= 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !nameA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && parsedIncomeA != nil
            && (!hasSecondMember || parsedIncomeB != nil)
            && parsedGoalTarget != nil
            && parsedGoalCurrent != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre (ej. Alex)", text: $nameA)
                        .accessibilityIdentifier("setupMemberAName")
                    TextField("Ingreso mensual (ej. 2400)", text: $incomeAText)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("setupMemberAIncome")
                } header: {
                    Text("Miembro 1")
                } footer: {
                    Text("El reparto de gastos se calcula a partir de los ingresos mensuales.")
                }

                Section("Miembro 2 (opcional)") {
                    TextField("Nombre (ej. Sam)", text: $nameB)
                        .accessibilityIdentifier("setupMemberBName")
                    TextField("Ingreso mensual (ej. 1800)", text: $incomeBText)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("setupMemberBIncome")
                }

                Section {
                    TextField("Nombre de la meta (ej. Fondo de emergencia)", text: $goalName)
                        .accessibilityIdentifier("setupGoalName")
                    TextField("Objetivo (ej. 10000)", text: $goalTargetText)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("setupGoalTarget")
                    TextField("Ahorrado hasta ahora (ej. 2500)", text: $goalCurrentText)
                        .keyboardType(.decimalPad)
                } header: {
                    Text("Meta de ahorro (opcional)")
                } footer: {
                    Text("Puedes dejar estos campos vacíos y crearla más tarde en Ajustes.")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(Color.bad)
                    }
                }

                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "lock.iphone")
                            .foregroundStyle(Color.accentGreen)
                        Text("Tus datos se guardan solo en este dispositivo. Podrás añadir cuentas y movimientos en el siguiente paso.")
                            .font(.caption)
                            .foregroundStyle(Color.muted)
                    }
                }
            }
            .navigationTitle("Crear mi hogar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Empezar") { save() }
                        .disabled(!canSave)
                        .accessibilityIdentifier("setupStartButton")
                }
            }
            .onChange(of: nameA) { _, _ in errorMessage = nil }
        }
    }

    private func save() {
        guard let incomeA = parsedIncomeA,
              let incomeB = parsedIncomeB,
              let goalTarget = parsedGoalTarget,
              let goalCurrent = parsedGoalCurrent else {
            errorMessage = "Revisa los importes: deben ser números positivos."
            return
        }
        AppDataService.createHousehold(
            memberAName: nameA,
            memberAIncome: incomeA,
            memberBName: hasSecondMember ? nameB : nil,
            memberBIncome: hasSecondMember ? incomeB : nil,
            goalName: goalName,
            goalTarget: goalTarget,
            goalCurrent: goalCurrent,
            context: context
        )
        dismiss()
    }
}
