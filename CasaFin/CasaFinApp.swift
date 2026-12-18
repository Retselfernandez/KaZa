import SwiftUI
import SwiftData

@main
struct CasaFinApp: App {
    private let container: ModelContainer

    init() {
        let schema = Schema([
            Member.self,
            SavingsGoal.self,
            CurrencyRate.self,
            Account.self,
            BankTransaction.self,
            BrokerPosition.self,
            BrokerOrder.self,
            PortfolioSnapshot.self,
            ExpenseItem.self,
            PurchasePlan.self
        ])
        do {
            let configuration = ModelConfiguration(schema: schema)
            container = try ModelContainer(for: schema, configurations: [configuration])
            #if DEBUG
            // Hooks exclusivos de tests UI / desarrollo. En Release no existen.
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-resetDemo") {
                AppDataService.loadDemo(context: container.mainContext)
            } else if args.contains("-resetEmpty") {
                AppDataService.deleteAll(context: container.mainContext)
            }
            #endif
        } catch {
            fatalError("No se ha podido crear el contenedor de datos: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(container)
    }
}
