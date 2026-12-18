import Foundation
import SwiftData
import Observation

enum BrokerTab: String, CaseIterable, Identifiable {
    case positions = "Posiciones"
    case performance = "Rendimiento"
    case orders = "Órdenes"

    var id: String { rawValue }
}

@MainActor
@Observable
final class BrokerPortfolioViewModel {
    var selectedTab: BrokerTab = .positions
    var editingPricePosition: BrokerPosition?
    var priceInput = ""
    var priceError: String?
    var showAddPosition = false
    var newTicker = ""
    var newCompany = ""
    var newShares = "1"
    var newCost = ""
    var newPrice = ""
    var addError: String?
    var positionToDelete: BrokerPosition?
    var showAddOrder = false
    var orderTicker = ""
    var orderSide: OrderSide = .buy
    var orderQuantity = "1"
    var orderPrice = ""
    var orderStatus = "Ejecutada"
    var orderError: String?
    var orderToDelete: BrokerOrder?

    func positions(for accountID: UUID, all: [BrokerPosition]) -> [BrokerPosition] {
        all.filter { $0.accountID == accountID }.sorted { $0.sortOrder < $1.sortOrder }
    }

    func orders(for accountID: UUID, all: [BrokerOrder]) -> [BrokerOrder] {
        all.filter { $0.accountID == accountID }.sorted { $0.date > $1.date }
    }

    func snapshots(for accountID: UUID, all: [PortfolioSnapshot]) -> [PortfolioSnapshot] {
        all.filter { $0.accountID == accountID }.sorted { $0.date < $1.date }
    }

    func totalValue(account: Account, positions: [BrokerPosition]) -> Double {
        FinanceEngine.brokerTotalValue(positions: positions, cash: account.cashBalance)
    }

    func totalGain(positions: [BrokerPosition]) -> Double {
        FinanceEngine.brokerPositionsValue(positions: positions) - FinanceEngine.brokerCostBasis(positions: positions)
    }

    func totalGainPercent(positions: [BrokerPosition]) -> Double {
        let cost = FinanceEngine.brokerCostBasis(positions: positions)
        guard cost > 0 else { return 0 }
        return totalGain(positions: positions) / cost
    }

    func beginEditPrice(for position: BrokerPosition) {
        editingPricePosition = position
        priceInput = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), position.currentPrice)
        priceError = nil
    }

    func savePrice(context: ModelContext, account: Account, allPositions: [BrokerPosition], snapshots: [PortfolioSnapshot]) -> Bool {
        guard let position = editingPricePosition else { return false }
        guard let value = CSVService.parseAmount(priceInput), value > 0 else {
            priceError = "Introduce un precio válido mayor que 0."
            return false
        }
        position.currentPrice = value
        FinanceEngine.recalculateBroker(account: account, positions: allPositions, snapshots: snapshots, context: context)
        try? context.save()
        editingPricePosition = nil
        priceError = nil
        return true
    }

    func resetNewPositionForm() {
        newTicker = ""
        newCompany = ""
        newShares = "1"
        newCost = ""
        newPrice = ""
        addError = nil
    }

    func addPosition(context: ModelContext, account: Account, allPositions: [BrokerPosition], snapshots: [PortfolioSnapshot]) -> Bool {
        let ticker = newTicker.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !ticker.isEmpty else {
            addError = "Indica el ticker (ej. NVDA)."
            return false
        }
        guard let shares = CSVService.parseAmount(newShares), shares > 0,
              let cost = CSVService.parseAmount(newCost), cost > 0,
              let price = CSVService.parseAmount(newPrice), price > 0 else {
            addError = "Cantidad, coste y precio deben ser números mayores que 0."
            return false
        }
        if allPositions.contains(where: { $0.accountID == account.id && $0.ticker.uppercased() == ticker }) {
            addError = "Ese ticker ya existe en la cartera. Edita su precio o elimínalo."
            return false
        }
        let nextOrder = (allPositions.filter { $0.accountID == account.id }.map(\.sortOrder).max() ?? -1) + 1
        let position = BrokerPosition(
            accountID: account.id,
            ticker: ticker,
            companyName: newCompany.trimmingCharacters(in: .whitespacesAndNewlines),
            shares: shares,
            averageCost: cost,
            currentPrice: price,
            sortOrder: nextOrder
        )
        context.insert(position)
        FinanceEngine.recalculateBroker(
            account: account,
            positions: allPositions + [position],
            snapshots: snapshots,
            context: context
        )
        try? context.save()
        resetNewPositionForm()
        showAddPosition = false
        return true
    }

    func delete(_ position: BrokerPosition, context: ModelContext, account: Account, allPositions: [BrokerPosition], snapshots: [PortfolioSnapshot]) {
        let remaining = allPositions.filter { $0.accountID == account.id && $0.id != position.id }
        context.delete(position)
        FinanceEngine.recalculateBroker(account: account, positions: remaining, snapshots: snapshots, context: context)
        try? context.save()
    }

    // MARK: - Orders

    func resetNewOrderForm() {
        orderTicker = ""
        orderSide = .buy
        orderQuantity = "1"
        orderPrice = ""
        orderStatus = "Ejecutada"
        orderError = nil
    }

    func addOrder(context: ModelContext, account: Account) -> Bool {
        let ticker = orderTicker.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !ticker.isEmpty else {
            orderError = "Indica el ticker de la orden."
            return false
        }
        guard let quantity = CSVService.parseAmount(orderQuantity), quantity > 0,
              let price = CSVService.parseAmount(orderPrice), price > 0 else {
            orderError = "Cantidad y precio deben ser números mayores que 0."
            return false
        }
        let order = BrokerOrder(
            accountID: account.id,
            date: Date(),
            ticker: ticker,
            side: orderSide,
            quantity: quantity,
            price: price,
            status: orderStatus
        )
        context.insert(order)
        try? context.save()
        resetNewOrderForm()
        showAddOrder = false
        return true
    }

    func delete(_ order: BrokerOrder, context: ModelContext) {
        context.delete(order)
        try? context.save()
    }
}
