import SwiftUI
import SwiftData

struct RootTabView: View {
    @AppStorage("themeMode") private var themeModeRaw = ThemeMode.system.rawValue
    @Query private var members: [Member]

    private var colorScheme: ColorScheme? {
        ThemeMode(rawValue: themeModeRaw)?.colorScheme
    }

    var body: some View {
        Group {
            if members.isEmpty {
                OnboardingView()
            } else {
                TabView {
                    DashboardView()
                        .tabItem { Label("Resumen", systemImage: "chart.pie.fill") }

                    AccountsView()
                        .tabItem { Label("Cuentas", systemImage: "building.columns.fill") }

                    ExpensesView()
                        .tabItem { Label("Gastos", systemImage: "cart.fill") }

                    SimulatorView()
                        .tabItem { Label("Simulador", systemImage: "calendar.badge.clock") }

                    SettingsView()
                        .tabItem { Label("Ajustes", systemImage: "gearshape.fill") }
                }
                .tint(Color.accentGreen)
            }
        }
        .preferredColorScheme(colorScheme)
    }
}
