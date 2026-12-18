import XCTest

final class CasaFinUITests: XCTestCase {

    private func launchDemo() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-resetDemo"]
        app.launch()
        return app
    }

    func testResumenYDrillDownBancoYBroker() {
        let app = launchDemo()

        // Resumen
        XCTAssertTrue(app.staticTexts["BALANCE CONSOLIDADO (EUR)"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Fondo de emergencia"].exists)
        XCTAssertTrue(app.staticTexts["REPARTO PROPORCIONAL"].exists)

        // Pestaña Cuentas
        app.tabBars.buttons["Cuentas"].tap()
        let bank = app.staticTexts["Cuenta Nórdica"]
        XCTAssertTrue(bank.waitForExistence(timeout: 8))
        bank.tap()

        XCTAssertTrue(app.staticTexts["FLUJO NETO DEL MES"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Alquiler"].waitForExistence(timeout: 5))
        // Volver a la lista de cuentas
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Entrar al broker
        let broker = app.staticTexts["Broker Global"]
        XCTAssertTrue(broker.waitForExistence(timeout: 5))
        if !broker.isHittable { app.swipeUp() }
        broker.tap()
        XCTAssertTrue(app.staticTexts["VALOR TOTAL DE LA CUENTA"].waitForExistence(timeout: 8))

        // Cambiar precio de VOO de 460 a 515
        let priceButton = app.buttons.containing(NSPredicate(format: "label CONTAINS '460'")).firstMatch
        XCTAssertTrue(priceButton.waitForExistence(timeout: 5))
        priceButton.tap()

        let priceField = app.textFields.firstMatch
        XCTAssertTrue(priceField.waitForExistence(timeout: 5))
        priceField.tap()
        if let current = priceField.value as? String {
            priceField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        priceField.typeText("515")
        app.navigationBars.buttons["Guardar"].tap()

        // Saldo esperado: 4.135 + 4 * (515 - 460) = 4.355 USD
        let totalLabel = app.staticTexts["brokerTotalValue"]
        XCTAssertTrue(totalLabel.waitForExistence(timeout: 8))
        XCTAssertTrue(
            totalLabel.label.contains("4.355") || totalLabel.label.contains("4355"),
            "Valor actual del broker: \(totalLabel.label)"
        )

        // Sub-pestañas Rendimiento y Órdenes
        app.buttons["Rendimiento"].tap()
        XCTAssertTrue(app.staticTexts["Rentabilidad del periodo"].waitForExistence(timeout: 5))
        app.buttons["Órdenes"].tap()
        XCTAssertTrue(app.staticTexts["VOO"].waitForExistence(timeout: 5))
    }

    func testAjustesTemaSistemaYAcercaDe() {
        let app = launchDemo()

        app.tabBars.buttons["Ajustes"].tap()
        XCTAssertTrue(app.staticTexts["Sueldos base"].waitForExistence(timeout: 8))

        // Selector de tema: Sistema / Claro / Oscuro
        let appearance = app.staticTexts["Apariencia"]
        var appearanceSwipes = 0
        while !appearance.isHittable && appearanceSwipes < 8 {
            app.swipeUp()
            appearanceSwipes += 1
        }
        XCTAssertTrue(appearance.waitForExistence(timeout: 5))
        XCTAssertTrue(app.segmentedControls.buttons["Sistema"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.segmentedControls.buttons["Claro"].exists)
        XCTAssertTrue(app.segmentedControls.buttons["Oscuro"].exists)

        // Acerca de KaZa
        let about = app.staticTexts["Acerca de KaZa"]
        var swipes = 0
        while !about.isHittable && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(about.waitForExistence(timeout: 5))
        about.tap()

        XCTAssertTrue(app.staticTexts["Desarrollada por"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Retsel"].exists)
        XCTAssertTrue(app.staticTexts["Versión"].exists)
        XCTAssertTrue(app.staticTexts["Tu hogar financiero global"].exists)
    }

    func testOnboardingCrearHogar() {
        let app = XCUIApplication()
        app.launchArguments = ["-resetEmpty"]
        app.launch()

        XCTAssertTrue(app.buttons["onboardingCreateHousehold"].waitForExistence(timeout: 10))
        app.buttons["onboardingCreateHousehold"].tap()

        let nameA = app.textFields["setupMemberAName"]
        XCTAssertTrue(nameA.waitForExistence(timeout: 5))
        nameA.tap()
        nameA.typeText("Alex")

        let incomeA = app.textFields["setupMemberAIncome"]
        incomeA.tap()
        incomeA.typeText("2400")

        let nameB = app.textFields["setupMemberBName"]
        nameB.tap()
        nameB.typeText("Sam")

        let incomeB = app.textFields["setupMemberBIncome"]
        incomeB.tap()
        incomeB.typeText("1800")

        let goalName = app.textFields["setupGoalName"]
        goalName.tap()
        goalName.typeText("Fondo de emergencia")

        let start = app.buttons["setupStartButton"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()

        XCTAssertTrue(app.staticTexts["BALANCE CONSOLIDADO (EUR)"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.tabBars.buttons["Cuentas"].exists)
    }

    func testOnboardingCargarDemo() {
        let app = XCUIApplication()
        app.launchArguments = ["-resetEmpty"]
        app.launch()

        let demo = app.buttons["onboardingLoadDemo"]
        XCTAssertTrue(demo.waitForExistence(timeout: 10))
        demo.tap()

        let confirm = app.buttons["Cargar demostración"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()

        XCTAssertTrue(app.staticTexts["BALANCE CONSOLIDADO (EUR)"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Fondo de emergencia"].exists)
    }
}
