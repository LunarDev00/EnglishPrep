import XCTest

final class FlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var next: XCUIElement { app.buttons["Дальше"] }

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    private func back() { app.navigationBars.buttons.firstMatch.tap() }

    private func answerOption(_ screen: String) {
        app.buttons[screen].tap()
        let option = app.buttons.matching(identifier: "option").element(boundBy: 1)
        XCTAssertTrue(option.waitForExistence(timeout: 3), "\(screen): пусто")
        option.tap()
        XCTAssertTrue(next.isHittable, "\(screen): после ответа нет «Дальше»")
        next.tap()
        XCTAssertTrue(app.buttons.matching(identifier: "option").firstMatch.waitForExistence(timeout: 2), "\(screen): нет следующего вопроса")
        back()
    }

    @MainActor
    func testWords() {
        // Карточки: переворот, ответы, озвучка
        app.buttons["Карточки"].tap()
        XCTAssertTrue(app.staticTexts["нажми, чтобы перевернуть"].waitForExistence(timeout: 3), "карточки пустые")
        app.staticTexts["нажми, чтобы перевернуть"].tap()
        XCTAssertFalse(app.staticTexts["нажми, чтобы перевернуть"].exists, "карточка не переворачивается")
        app.buttons["Прослушать"].tap()
        app.buttons["Знаю"].tap()
        app.buttons["Не знаю"].tap()
        back()

        answerOption("Тест EN → RU")
        answerOption("Тест RU → EN")

        // Ввод слова: ответ проверяется, «Дальше» ведёт к следующему
        app.buttons["Написать слово"].tap()
        let field = app.textFields["Слово по-английски"]
        XCTAssertTrue(field.waitForExistence(timeout: 3), "ввод пустой")
        field.tap()
        field.typeText("xyz")
        app.buttons["Проверить"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Правильно:'")).firstMatch.waitForExistence(timeout: 2), "нет проверки ответа")
        next.tap()
        XCTAssertTrue(app.buttons["Проверить"].waitForExistence(timeout: 2))
        back()

        // Прогресс обновился после верного ответа в карточках
        XCTAssertTrue(app.staticTexts["Выучено"].exists)
    }

    @MainActor
    func testGerund() {
        app.tabBars.buttons["Герундий"].tap()
        answerOption("Определи форму герундия")
        answerOption("Определи функцию")

        app.buttons["Перевод предложений"].tap()
        XCTAssertTrue(app.buttons["Показать перевод"].waitForExistence(timeout: 3), "перевод пустой")
        app.buttons["Показать перевод"].tap()
        app.buttons["Перевёл"].tap()
        XCTAssertTrue(app.buttons["Показать перевод"].waitForExistence(timeout: 2), "нет следующего предложения")
        back()

        // Разбор отдельного предложения
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'taking away'")).firstMatch
        for _ in 0..<5 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(app.staticTexts["Отнимая тепло, мы превращаем воду в лёд."].waitForExistence(timeout: 2), "разбор не открылся")
    }

    @MainActor
    func testSectionPickerAndTheory() {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Раздел'")).firstMatch.tap()
        app.buttons["Unit 9. Nuclear Energy (с. 105–106)"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label ENDSWITH 'из 15'")).firstMatch.exists, "фильтр по юниту не работает")

        app.tabBars.buttons["Теория"].tap()
        app.buttons["Обозначения и функции"].tap()
        XCTAssertTrue(app.staticTexts["G Perfect Passive"].waitForExistence(timeout: 2), "глава теории пустая")
        back()
        app.buttons["Тема 3.3. Независимый герундиальный оборот (с. 28–30)"].tap()
        XCTAssertTrue(app.staticTexts["Алгоритм перевода:"].waitForExistence(timeout: 2), "глава темы пустая")
        back()
        app.swipeUp()
        app.buttons["Сбросить прогресс"].tap()
        app.buttons["Сбросить"].tap()
    }
}
