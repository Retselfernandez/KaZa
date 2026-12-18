import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Member.sortOrder) private var members: [Member]
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @Query(sort: \BankTransaction.date, order: .reverse) private var transactions: [BankTransaction]
    @Query private var positions: [BrokerPosition]
    @Query(sort: \ExpenseItem.sortOrder) private var expenses: [ExpenseItem]
    @Query private var goals: [SavingsGoal]
    @Query private var rates: [CurrencyRate]

    @State private var viewModel = DashboardViewModel()

    private var summary: DashboardSummary {
        viewModel.summary(
            members: members,
            accounts: accounts,
            transactions: transactions,
            positions: positions,
            expenses: expenses,
            goal: goals.first,
            rates: rates
        )
    }

    private var sortedRates: [CurrencyRate] {
        let order = ["USD", "CLP", "VES"]
        return rates.sorted { lhs, rhs in
            (order.firstIndex(of: lhs.code.uppercased()) ?? 99) < (order.firstIndex(of: rhs.code.uppercased()) ?? 99)
        }
    }

    private var sortedMembers: [Member] {
        members.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        let data = summary
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    KaZaBrandHeader(height: 58, alignment: .leading)
                        .padding(.top, 2)
                    balanceCard(data)
                    goalCard(data)
                    splitCard(data)
                    fxCard
                    flowCard(data)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(Color.appBackground.ignoresSafeArea())
            .navigationTitle("Resumen")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                guard !viewModel.didAutoRefresh else { return }
                viewModel.didAutoRefresh = true
                await viewModel.refreshRates(context: context, rates: rates)
            }
        }
    }

    // MARK: - Balance

    private func balanceCard(_ data: DashboardSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("BALANCE CONSOLIDADO (EUR)")
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Color.accentGreen.opacity(0.9))
            Text(data.consolidatedBalanceEUR.money("EUR"))
                .font(.system(size: 35, weight: .bold, design: .rounded))
                .foregroundStyle(data.consolidatedBalanceEUR >= 0 ? Color.accentGreen : Color.bad)
                .minimumScaleFactor(0.55)
                .lineLimit(1)
            Text("\(accounts.count) cuentas en ES · CL · VE · US")
                .font(.subheadline)
                .foregroundStyle(Color.muted)
            Divider()
            HStack {
                Label("Activos \(data.totalAssetsEUR.money("EUR"))", systemImage: "arrow.up.right.circle.fill")
                    .foregroundStyle(Color.accentGreen)
                Spacer()
                Label("Deudas \(abs(data.totalLiabilitiesEUR).money("EUR"))", systemImage: "arrow.down.right.circle.fill")
                    .foregroundStyle(Color.bad)
            }
            .font(.caption.weight(.semibold))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color.accentSoft, Color.appCard],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.accentGreen.opacity(0.18), lineWidth: 1)
        )
    }

    // MARK: - Goal

    private func goalCard(_ data: DashboardSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(goals.first?.name ?? "Meta de ahorro")
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text("Meta fija de ahorro")
                        .font(.caption)
                        .foregroundStyle(Color.muted)
                }
                Spacer()
                Text(data.goalProgress.percent(1))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.accentGreen)
            }
            ProgressView(value: min(max(data.goalProgress, 0), 1))
                .tint(Color.accentGreen)
                .scaleEffect(x: 1, y: 1.8, anchor: .center)
            HStack {
                Text("Ahorrado \(data.goalCurrent.money("EUR"))")
                Spacer()
                Text("Objetivo \(data.goalTarget.money("EUR"))")
            }
            .font(.caption)
            .foregroundStyle(Color.muted)
            Text("Faltan \((max(data.goalTarget - data.goalCurrent, 0)).money("EUR")) para alcanzarla")
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.accentGreen)
        }
        .appCard()
    }

    // MARK: - Split

    private func splitCard(_ data: DashboardSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(
                title: "Reparto proporcional",
                trailing: "\(data.splitA.percent()) / \(data.splitB.percent())"
            )
            Text("Calculado automáticamente según los sueldos base")
                .font(.caption)
                .foregroundStyle(Color.muted)

            ForEach(Array(sortedMembers.enumerated()), id: \.element.id) { index, member in
                let share = index == 0 ? data.splitA : data.splitB
                let expenseShare = index == 0 ? data.splitExpenseA : data.splitExpenseB
                let color = Color(hex: member.colorHex)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        HStack(spacing: 6) {
                            Circle().fill(color).frame(width: 9, height: 9)
                            Text(member.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.ink)
                            Text(share.percent())
                                .font(.caption)
                                .foregroundStyle(Color.muted)
                        }
                        Spacer()
                        Text(member.monthlyIncome.money("EUR"))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.ink)
                    }
                    SplitBar(leadingShare: share, leadingColor: color, trailingColor: color.opacity(0.2))
                    Text("Parte del plan de gastos: \(expenseShare.money("EUR"))")
                        .font(.caption2)
                        .foregroundStyle(Color.muted)
                }
            }
        }
        .appCard()
    }

    // MARK: - FX card

    private var fxCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    SectionHeader(title: "Tasas de cambio", trailing: "Base EUR")
                }
                Spacer()
            }
            HStack(spacing: 8) {
                ForEach(sortedRates) { rate in
                    ratePill(rate)
                }
            }
            if let message = viewModel.refreshMessage {
                Label(message, systemImage: viewModel.lastSource == .fallback ? "wifi.slash" : "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(viewModel.lastSource == .fallback ? Color.warn : Color.accentGreen)
            }
            Button {
                Task { await viewModel.refreshRates(context: context, rates: rates) }
            } label: {
                HStack {
                    if viewModel.isRefreshingRates {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text(viewModel.isRefreshingRates ? "Actualizando…" : "Actualizar tasas en vivo")
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accentGreen)
            .disabled(viewModel.isRefreshingRates)
        }
        .appCard()
    }

    private func ratePill(_ rate: CurrencyRate) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(rate.code.uppercased())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.ink)
                if rate.isVolatile {
                    Text("Volátil")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color.warn)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.warn.opacity(0.15))
                        .clipShape(Capsule())
                }
            }
            Text(rate.rate.number(decimals: rate.code.uppercased() == "VES" ? 2 : 4))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.ink)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text("1 EUR =")
                .font(.system(size: 10))
                .foregroundStyle(Color.muted)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.line, lineWidth: 1))
    }

    // MARK: - Monthly flow

    private func flowCard(_ data: DashboardSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Flujo mensual", trailing: "Ingresos vs gastos (EUR)")
            if data.flows.isEmpty {
                Text("Añade o importa movimientos en tus cuentas para ver el flujo mensual.")
                    .font(.subheadline)
                    .foregroundStyle(Color.muted)
            } else {
                Chart {
                    ForEach(data.flows) { flow in
                        BarMark(
                            x: .value("Mes", flow.label),
                            y: .value("Importe", flow.incomeEUR)
                        )
                        .foregroundStyle(by: .value("Serie", "Ingresos"))
                        .position(by: .value("Serie", "Ingresos"))
                        .cornerRadius(4)

                        BarMark(
                            x: .value("Mes", flow.label),
                            y: .value("Importe", flow.expenseEUR)
                        )
                        .foregroundStyle(by: .value("Serie", "Gastos"))
                        .position(by: .value("Serie", "Gastos"))
                        .cornerRadius(4)
                    }
                }
                .chartForegroundStyleScale(["Ingresos": Color.accentGreen, "Gastos": Color.bad])
                .chartLegend(position: .top, alignment: .leading)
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
                    AxisMarks { value in
                        AxisValueLabel {
                            if let label = value.as(String.self) {
                                Text(label)
                                    .font(.caption2)
                                    .foregroundStyle(Color.muted)
                            }
                        }
                    }
                }
                .frame(height: 220)

                HStack(spacing: 10) {
                    ForEach(data.flows) { flow in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(flow.label)
                                .font(.caption2)
                                .foregroundStyle(Color.muted)
                                .lineLimit(1)
                            Text(flow.netEUR.signedMoney("EUR"))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(flow.netEUR >= 0 ? Color.accentGreen : Color.bad)
                                .minimumScaleFactor(0.6)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(Color.appBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
        .appCard()
    }
}
