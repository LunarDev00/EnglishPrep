import XCTest

final class FlowTests: XCTestCase {
    @MainActor
    func testTrainersRespondToTaps() {
        let app = XCUIApplication()
        app.launch()

        // Слова → карточки
        app.buttons["Карточки"].tap()
        XCTAssertTrue(app.buttons["Знаю"].waitForExistence(timeout: 3), "карточки пустые")
        app.buttons["Знаю"].tap()
        app.buttons["Прослушать"].tap()
        app.navigationBars.buttons.firstMatch.tap()

        // Тест EN → RU: выбор варианта показывает «Дальше»
        app.buttons["Тест EN → RU"].tap()
        let next = app.buttons["Дальше"]
        XCTAssertTrue(app.buttons["Прослушать"].waitForExistence(timeout: 3), "тест пустой")
        app.buttons.matching(identifier: "option").element(boundBy: 2).tap()
        XCTAssertTrue(next.isHittable, "после ответа нет «Дальше»")
        next.tap()
        app.navigationBars.buttons.firstMatch.tap()

        // Причастия → форма
        app.tabBars.buttons["Причастия"].tap()
        app.buttons["Определи форму причастия"].tap()
        XCTAssertTrue(app.buttons["PII"].waitForExistence(timeout: 3), "тест формы пустой")
        app.buttons["PII"].tap()
        XCTAssertTrue(next.isHittable)
        next.tap()
        app.navigationBars.buttons.firstMatch.tap()

        // Перевод предложений
        app.buttons["Перевод предложений"].tap()
        XCTAssertTrue(app.buttons["Показать перевод"].waitForExistence(timeout: 3), "перевод пустой")
        app.buttons["Показать перевод"].tap()
        XCTAssertTrue(app.buttons["Перевёл"].waitForExistence(timeout: 2))
    }
}
