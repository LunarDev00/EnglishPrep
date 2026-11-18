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

    /// Выбор модуля в меню «Модуль N · Название».
    @discardableResult
    @MainActor
    private func selectModule(_ n: Int) -> Bool {
        let name = ["", "Энергетика", "Электротехника", "Теплоэнергетика", "Возобновляемые источники",
                    "Радиотехника", "Электроника", "Цифровые технологии", "Выдающиеся учёные"][n]
        let label = "Модуль \(n) · \(name)"
        guard let picker = app.buttons["modulePicker"].exists ? app.buttons["modulePicker"]
              : app.buttons.matching(NSPredicate(format: "label CONTAINS 'Модуль'")).firstMatch as XCUIElement?,
              picker.waitForExistence(timeout: 2) else { return false }
        if picker.label.contains(label) { return true }  // уже выбран
        picker.tap()
        let option = app.buttons[label]
        guard option.waitForExistence(timeout: 2) else { return false }
        option.tap()
        return true
    }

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
        app.tabBars.buttons["Грамматика"].tap()
        // Убеждаемся, что выбран Модуль 3
        selectModule(3)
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
        app.tabBars.buttons["Грамматика"].tap()
        // Прошлые тесты могли оставить другой модуль в UserDefaults
        selectModule(3)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Раздел'")).firstMatch.tap()
        app.buttons["Unit 9. Set expressions and Prepositions (с. 102–104) — Ex. 1"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label ENDSWITH 'из 15'")).firstMatch.exists, "фильтр по юниту не работает")

        app.tabBars.buttons["Теория"].tap()
        selectModule(3)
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

    @MainActor
    func testModule2() {
        // Новый модуль из PDF «разбор всех модулей»: причастие, словарь, теория
        app.tabBars.buttons["Грамматика"].tap()
        XCTAssertTrue(selectModule(2), "нет переключателя модулей")
        XCTAssertTrue(app.buttons["Определи форму причастия"].waitForExistence(timeout: 3), "нет теста на причастие")
        answerOption("Определи форму причастия")

        app.tabBars.buttons["Теория"].tap()
        selectModule(2)
        let chapter = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Тема 2.'")).firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 3), "глав теории Модуля 2 нет")
        chapter.tap()
        XCTAssertTrue(app.staticTexts.firstMatch.exists)
        back()
    }

    @MainActor
    func testModule1() {
        // Грамматика: переключение на Модуль 1 показывает его предложения и тест
        app.tabBars.buttons["Грамматика"].tap()
        XCTAssertTrue(selectModule(1), "нет переключателя модулей")

        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Computers have successfully been converting'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3), "предложений Модуля 1 нет в списке")
        XCTAssertTrue(app.buttons["Определи время и залог"].exists, "нет теста на время и залог")
        XCTAssertFalse(app.buttons["Определи функцию"].exists, "в Модуле 1 не должно быть теста на функцию")
        answerOption("Определи время и залог")

        // Теория Модуля 1: главы с материалом
        app.tabBars.buttons["Теория"].tap()
        selectModule(1)
        XCTAssertTrue(app.buttons["Модуль 1. Условные обозначения"].waitForExistence(timeout: 3), "глав теории Модуля 1 нет")
        app.buttons["Модуль 1. Условные обозначения"].tap()
        XCTAssertTrue(app.staticTexts["Начальная форма: work, go"].waitForExistence(timeout: 2), "глава теории пустая")
        back()

        // Слова Модуля 1: свой словарь
        app.tabBars.buttons["Слова"].tap()
        selectModule(1)
        let word = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'конденсатор' OR label CONTAINS 'Конденсатор'")).firstMatch
        for _ in 0..<8 where !word.exists { app.swipeUp() }
        XCTAssertTrue(word.waitForExistence(timeout: 2), "слов Модуля 1 нет")
    }
}
