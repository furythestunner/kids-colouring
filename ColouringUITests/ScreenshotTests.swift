import XCTest

/// Walks through the app in the simulator and saves screenshots for review.
/// CI sets TEST_RUNNER_SCREENSHOT_DIR, which reaches the runner as SCREENSHOT_DIR.
final class ScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        // Every screen, lying and standing: on a slow cloud Mac one turn of the iPad can take a minute (2026-12-26).
        if name.contains("testScreens") { executionTimeAllowance = 480 }
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
        app.launchArguments = ["-test.noWelcome", "YES", "-test.wrongStays", "YES"]
        app.launch()
    }

    func testTour() {
        shot("01-home")
        let free = app.buttons["mode-free"]
        XCTAssertTrue(free.waitForExistence(timeout: 5), "no game cards on the home screen")
        free.tap()
        shot("01b-mode-folders")

        let theme = app.buttons["folder-basic"]
        XCTAssertTrue(theme.waitForExistence(timeout: 10), "no folder card")
        theme.tap()
        let hazi = app.buttons["theme-hazi"]
        XCTAssertTrue(hazi.waitForExistence(timeout: 10), "no Háziállatok folder")
        hazi.tap()
        shot("02-sheets")

        app.buttons["sheet-0"].tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        shot("03-empty-canvas")

        draw(canvas, tool: "tool-crayon", from: (0.08, 0.12), to: (0.50, 0.16))
        draw(canvas, tool: "tool-crayon", from: (0.08, 0.15), to: (0.50, 0.19))
        draw(canvas, tool: "tool-marker", from: (0.08, 0.30), to: (0.50, 0.34))
        draw(canvas, tool: "tool-pencil", from: (0.08, 0.45), to: (0.50, 0.49))
        app.buttons["brush-size"].tap() // medium -> thick
        draw(canvas, tool: "tool-marker", from: (0.55, 0.40), to: (0.58, 0.95))
        app.buttons["brush-size"].tap() // thick -> thin
        draw(canvas, tool: "tool-marker", from: (0.62, 0.40), to: (0.65, 0.95))
        app.buttons["brush-size"].tap() // back to medium
        draw(canvas, tool: "tool-brush", from: (0.70, 0.40), to: (0.73, 0.95))
        draw(canvas, tool: "tool-brush", from: (0.70, 0.95), to: (0.73, 0.40))
        draw(canvas, tool: "tool-marker", from: (0.40, 0.60), to: (0.90, 0.62))
        draw(canvas, tool: "tool-marker", from: (0.90, 0.64), to: (0.40, 0.60))
        shot("03b-brush-sizes")

        app.buttons["colour-button"].tap()
        pause(0.4)
        shot("04-colour-panel")
        app.buttons["swatch-4"].tap()

        // New tools: roller band, spray can, then the paint bucket fills one area (and undo takes it back).
        draw(canvas, tool: "tool-roller", from: (0.08, 0.80), to: (0.50, 0.84))
        draw(canvas, tool: "tool-spray", from: (0.55, 0.08), to: (0.58, 0.35))
        app.buttons["tool-bucket"].tap()
        tap(canvas, (0.5, 0.5))
        pause(0.5)
        shot("04b-roller-spray-bucket")
        app.buttons["undo"].tap()

        draw(canvas, tool: "tool-glitter", from: (0.08, 0.62), to: (0.50, 0.66))
        draw(canvas, tool: "tool-glitter", from: (0.08, 0.66), to: (0.50, 0.70))
        draw(canvas, tool: "tool-rainbow", from: (0.60, 0.10), to: (0.90, 0.90))
        draw(canvas, tool: "tool-eraser", from: (0.30, 0.05), to: (0.32, 0.95))

        app.buttons["tool-sticker"].tap()
        pause(0.4)
        shot("05-sticker-panel")
        app.buttons["sticker-3"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.25)).tap()
        app.buttons["tool-sticker"].tap()
        app.buttons["sticker-0"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.85)).tap()
        pause(0.5)
        shot("06-all-tools")

        app.buttons["undo"].tap()
        pause(0.5)
        shot("07-after-undo")

        // The eraser takes the butterfly sticker off; clear all asks, empties, and undo brings it back.
        app.buttons["tool-sticker"].tap()
        app.buttons["sticker-3"].tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.85)).tap()
        draw(canvas, tool: "tool-eraser", from: (0.70, 0.25), to: (0.86, 0.25))
        pause(0.5)
        shot("07b-sticker-erased")
        app.buttons["clear"].tap()
        pause(0.5)
        shot("07c-clear-check")
        app.buttons["clear-yes"].tap()
        pause(0.5)
        shot("07d-cleared")
        app.buttons["undo"].tap()
        pause(0.5)
        shot("07e-clear-undone")

        // Pinch zoom, draw a little while zoomed, then the zoom-out button.
        canvas.pinch(withScale: 2.5, velocity: 2)
        pause(0.5)
        draw(canvas, tool: "tool-pencil", from: (0.46, 0.50), to: (0.54, 0.52))
        pause(0.5)
        shot("07f-zoomed")
        let reset = app.buttons["zoom-reset"]
        XCTAssertTrue(reset.waitForExistence(timeout: 3), "no zoom-out button")
        reset.tap()
        pause(0.5)
        shot("07g-zoom-reset")

        // Green check: the word card (the sun is "NAP"), then a party, then the picture closes.
        app.buttons["done"].tap()
        let firstLetter = app.buttons["word-letter-0"]
        if firstLetter.waitForExistence(timeout: 5) {
            sleep(3)
            firstLetter.tap()
            sleep(3)
        }
        shot("07h-celebration")
        sleep(5)
        shot("07i-after-done")

        app.buttons["back"].firstMatch.tap()
        sleep(3)
        shot("08-home-after")
        openGallery()
        pause(0.5)
        shot("09-gallery")

        let art = app.buttons["art-0"]
        if art.waitForExistence(timeout: 5) {
            art.tap()
            sleep(2)
            shot("10-reopened")
            app.buttons["back"].firstMatch.tap()
        }
        goHome()
        pause(0.5)

        // Parent area: solve the sum shown on screen.
        app.buttons["parent"].tap()
        let sum = app.staticTexts.matching(NSPredicate(format: "label CONTAINS ' + '")).firstMatch
        XCTAssertTrue(sum.waitForExistence(timeout: 5), "no parent sum")
        shot("11-parent-gate")
        let parts = sum.label.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }
        if parts.count >= 2, let a = Int(parts[0]), let b = Int(parts[1]) {
            for digit in String(a + b) { app.buttons["key-\(digit)"].tap() }
            app.buttons["key-OK"].tap()
            pause(0.5)
            shot("12-parent-settings")
            app.swipeUp()
            pause(0.5)
            shot("12b-parent-settings-lower")
        }
    }

    /// Tap fill, then assisted colouring, on the first sheet.
    func testModes() {
        let fill = openSheet(mode: "mode-tapFill")
        tap(fill, (0.50, 0.45))
        pickColour(7)
        tap(fill, (0.04, 0.50))
        app.buttons["tool-crayon"].tap()
        pickColour(3)
        tap(fill, (0.86, 0.18))
        app.buttons["tool-glitter"].tap()
        pickColour(4)
        tap(fill, (0.14, 0.84))
        app.buttons["tool-rainbow"].tap()
        tap(fill, (0.50, 0.12))
        pause(0.5)
        shot("21-tap-fill")

        let assisted = openSheet(mode: "mode-assisted")
        draw(assisted, tool: "tool-crayon", from: (0.50, 0.45), to: (0.97, 0.50))
        pickColour(9)
        draw(assisted, tool: "tool-marker", from: (0.03, 0.10), to: (0.95, 0.92))
        pickColour(10)
        draw(assisted, tool: "tool-glitter", from: (0.45, 0.40), to: (0.05, 0.60))
        pause(0.5)
        shot("22-assisted")
    }

    /// The drawn moves of both mascots, standing still, with the loose brush of the toss.
    func testMascots() {
        app.terminate()
        app.launchArguments = ["-test.mascots", "YES"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["mascot-preview"].waitForExistence(timeout: 10), "no mascot preview")
        pause(0.5)
        shot("mascots-poses")
    }

    /// The parties with the drawn moves: dance, turn, jump, wave.
    func testMascotParty() {
        for kind in ["show", "dance", "spin", "jumper", "wave", "runner", "balloons", "rainbow", "peekaboo", "toss"] {
            app.terminate()
            app.launchArguments = ["-test.party", kind]
            app.launch()
            // No element query: the party animates all the time and a query waits for it to settle.
            for i in 1...4 { shot("party-\(kind)-\(i)") }
        }
        XCTAssertEqual(app.state, .runningForeground, "the app stopped during a party")
    }

    /// The mascot that dances along the bottom when the main menu opens; afterwards the cards open as before.
    func testMenuGreeting() {
        app.terminate()
        app.launchArguments = ["-test.noWelcome", "YES", "-test.menuGreeting", "YES"]
        app.launch()
        for i in 1...8 { shot("menu-greeting-\(i)") }
        pause(5)
        let free = app.buttons["mode-free"]
        XCTAssertTrue(free.waitForExistence(timeout: 10), "no main menu")
        shot("menu-greeting-gone")
        free.tap()
        pause(1.5)
        XCTAssertFalse(free.exists && free.isHittable, "a card does not open after the greeting")
    }

    /// The welcome screen: the mascots greet, then the home opens out of the paint ring.
    func testWelcome() {
        app.terminate()
        app = XCUIApplication()
        app.launch()
        // No element query before the shots: the welcome animates all the time and a query waits for it to settle.
        // Shots back to back: each takes a moment, so together they cover the whole welcome and the zoom.
        for i in 1...9 { shot("w\(i)") }
        pause(1.0)
        XCTAssertTrue(app.buttons["mode-free"].waitForExistence(timeout: 10), "home did not open after the welcome")
        shot("w6-home")
    }

    /// Hold a card and drag it: the cards change places, a held card alone does not move, and the order survives a restart.
    func testMenuOrder() {
        // Without the "Folytasd" card (an earlier test may have left a drawing), so the first card is really first.
        app.terminate()
        app.launchArguments = ["-test.noWelcome", "YES", "-test.noContinue", "YES"]
        app.launch()
        let free = app.buttons["mode-free"], paper = app.buttons["paper"], mirror = app.buttons["mirror-menu"]
        XCTAssertTrue(free.waitForExistence(timeout: 10), "no game cards on the home screen")
        let first = free.frame, second = paper.frame
        XCTAssertLessThan(first.minX, second.minX)

        free.press(forDuration: 1.2)
        pause(1.0)
        XCTAssertTrue(free.exists, "holding a card opened the game")
        XCTAssertEqual(free.frame.minX, first.minX, accuracy: 4, "holding alone moved the card")

        free.press(forDuration: 1.2, thenDragTo: mirror)
        pause(1.5)
        shot("01c-menu-moved")
        XCTAssertGreaterThan(free.frame.minX, second.maxX, "the card did not move to the third place")
        XCTAssertEqual(paper.frame.minX, first.minX, accuracy: 4, "the other cards did not make room")

        app.terminate()
        app.launch()
        XCTAssertTrue(free.waitForExistence(timeout: 10), "no game cards after the restart")
        XCTAssertGreaterThan(free.frame.minX, second.maxX, "the order was not remembered")

        // Back to the first place, so the other tests see the original menu. A tap still opens a game.
        free.press(forDuration: 1.2, thenDragTo: paper)
        pause(1.5)
        XCTAssertEqual(free.frame.minX, first.minX, accuracy: 4, "the card did not move back")
        free.tap()
        XCTAssertTrue(app.buttons["folder-basic"].waitForExistence(timeout: 10), "a tap no longer opens the game")
    }

    /// The three tabs, the "Folytasd" card (comes with a started drawing, goes after the green done), and hiding a card.
    func testMenuTabs() {
        // The bin deletes at once here, so a drawing that another test left half done cannot take the "Folytasd" place.
        app.terminate()
        app.launchArguments = ["-test.noWelcome", "YES", "-test.binExpired", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-games"].waitForExistence(timeout: 10), "no tabs on the home screen")
        app.buttons["tab-games"].tap()
        XCTAssertTrue(app.buttons["balloon-game"].waitForExistence(timeout: 5), "no games on the games tab")
        XCTAssertFalse(app.buttons["mode-free"].exists, "a drawing card is on the games tab")
        XCTAssertLessThanOrEqual(app.buttons["balloon-game"].frame.maxY, app.buttons["parent"].frame.minY, "the third row of cards is cut off")
        XCTAssertLessThan(app.buttons["story"].frame.minY + 20, app.buttons["parent"].frame.minY, "nothing shows of the fourth row")
        shot("02a-tab-games")
        let music = app.buttons["home-music"]
        XCTAssertTrue(music.exists, "no music switch on the home screen")
        let musicWas = music.value as? String
        music.tap()
        let musicSwitch = app.buttons["music-switch"]
        XCTAssertTrue(musicSwitch.waitForExistence(timeout: 5), "the music button opened no panel")
        let volume = app.sliders["music-volume"]
        XCTAssertTrue(volume.exists, "no music volume slider in the music panel")
        musicSwitch.tap()
        pause(0.5)
        XCTAssertNotEqual(musicSwitch.value as? String, musicWas, "the music switch did not change")
        // A tap on the track sets the volume (the custom slider does not take adjust(toNormalizedSliderPosition:)).
        volume.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)).tap()
        pause(0.5)
        XCTAssertEqual(musicSwitch.value as? String, "be", "moving the volume did not turn the music back on")
        shot("02a1-music-panel")
        volume.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap() // back near the start value
        if musicSwitch.value as? String != musicWas { musicSwitch.tap() }
        app.buttons["music-close"].tap()
        pause(0.5)
        XCTAssertEqual(music.value as? String, musicWas, "the music button did not follow the panel")
        app.swipeUp()
        app.swipeUp()
        pause(1.5)
        XCTAssertLessThanOrEqual(app.buttons["sound-quiz"].frame.maxY, app.buttons["parent"].frame.minY, "the last card stays behind the parents' strip")
        shot("02a2-tab-games-scrolled")

        let canvas = openSheet(mode: "mode-free")
        draw(canvas, tool: "tool-crayon", from: (0.35, 0.45), to: (0.65, 0.55))
        sleep(3) // autosave
        app.buttons["home"].firstMatch.tap()
        let go = app.buttons["continue"]
        XCTAssertTrue(go.waitForExistence(timeout: 10), "no Folytasd card after a started drawing")
        shot("02b-tab-drawing-continue")
        func pictures() -> Int { app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'art-'")).count }
        openGallery()
        pause(1)
        let before = pictures() // the started drawing is not among the finished ones yet

        app.buttons["tab-drawing"].tap()
        go.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "Folytasd did not open the drawing")
        app.buttons["done"].tap()
        let letter = app.buttons["word-letter-0"]
        if letter.waitForExistence(timeout: 5) { sleep(3); letter.tap() }
        sleep(9) // the party
        goHome()
        pause(1)
        openGallery()
        XCTAssertTrue(app.buttons["art-0"].waitForExistence(timeout: 5), "the finished drawing is not in Kész rajzok")
        XCTAssertEqual(pictures(), before + 1, "Kész rajzok must get the drawing with the green done, and only then")
        shot("02c-tab-gallery")
        app.buttons["tab-drawing"].tap()
        shot("02d-after-done")
        XCTAssertFalse(go.exists, "Folytasd is still there after the green done")

        // The parents' menu hides a card, and "Mind látszik" brings it back.
        openCardSettings()
        shot("02e-card-settings")
        let scratch = app.switches["show-scratch"]
        XCTAssertTrue(scratch.waitForExistence(timeout: 5), "no switch for the scratch card")
        scratch.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        closeParents()
        pause(1)
        XCTAssertFalse(app.buttons["scratch"].exists, "the hidden card still shows")
        shot("02f-hidden-card")
        openCardSettings()
        let all = app.buttons["show-all-cards"]
        scrollTo(all, in: app)
        all.tap()
        closeParents()
        XCTAssertTrue(app.buttons["scratch"].waitForExistence(timeout: 5), "the hidden card did not come back")
    }

    /// Two started drawings: the newer is on "Folytasd", the older in the bin. A tap takes it out; after 7 days it is deleted.
    func testBin() {
        for _ in 0..<2 {
            let canvas = openSheet(mode: "mode-free")
            draw(canvas, tool: "tool-crayon", from: (0.35, 0.45), to: (0.65, 0.55))
            sleep(3) // autosave
            app.buttons["home"].firstMatch.tap()
        }
        func binned() -> Int { app.buttons.matching(NSPredicate(format: "identifier MATCHES 'bin-[0-9]+'")).count }
        openGallery()
        shot("02g-gallery-bin-button")
        let bin = app.buttons["bin-open"]
        XCTAssertTrue(bin.waitForExistence(timeout: 5), "no bin button")
        bin.tap()
        pause(1)
        shot("02h-bin")
        let before = binned()
        XCTAssertGreaterThanOrEqual(before, 1, "the older drawing is not in the bin")
        app.buttons["bin-0"].tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "the binned drawing did not open")
        app.buttons["home"].firstMatch.tap()
        XCTAssertTrue(app.buttons["continue"].waitForExistence(timeout: 10), "no Folytasd card")
        openGallery()
        bin.tap()
        pause(1)
        XCTAssertEqual(binned(), before, "the two drawings must change places")

        app.terminate()
        app.launchArguments = ["-test.noWelcome", "YES", "-test.binExpired", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["continue"].waitForExistence(timeout: 10), "the bin deleted the Folytasd drawing")
        pause(2)
        openGallery()
        pause(1)
        XCTAssertFalse(bin.exists, "the old drawings are still in the bin")
    }

    /// The parents' letter set (A, B, ZS): Betűk shows only these, the cat asks for A or B; then every letter is back.
    /// Without the switch for bigger numbers, Számok ends at 10.
    func testLetterSet() {
        openMenu("learn-numbers")
        XCTAssertTrue(app.buttons["learn-10"].exists, "10 must be in the list")
        XCTAssertFalse(app.buttons["learn-11"].exists, "the list must end at 10")
        shot("180-numbers-to-10")
        goHome()

        openParents(category: "parent-cat-games", row: "letter-set")
        XCTAssertTrue(app.buttons["letter-chip-A"].waitForExistence(timeout: 5), "no letters to choose")
        if app.buttons["letters-all"].exists && app.buttons["letters-all"].isEnabled { app.buttons["letters-all"].tap() }
        for letter in ["A", "B", "ZS"] {
            let chip = app.buttons["letter-chip-\(letter)"]
            scrollTo(chip, in: app)
            chip.tap()
        }
        pause(0.3)
        shot("181-letter-set")
        closeParents()

        openMenu("learn-letters")
        XCTAssertTrue(app.buttons["learn-2"].waitForExistence(timeout: 5), "three letters must be in the list")
        XCTAssertEqual(app.buttons["learn-2"].label, "ZS")
        XCTAssertFalse(app.buttons["learn-3"].exists, "only the chosen letters may be in the list")
        shot("182-letters-chosen")
        goHome()
        openMenu("letter-hunt")
        let target = app.descendants(matching: .any)["hunt-target"]
        XCTAssertTrue(target.waitForExistence(timeout: 5), "no asked letter")
        XCTAssertTrue(["A", "B"].contains(target.label), "the cat asks for \(target.label)")
        shot("183-hunt-chosen")
        goHome()
        openMenu("balloon-game")
        pause(1)
        shot("184-balloons-chosen")
        goHome()

        openParents(category: "parent-cat-games", row: "letter-set")
        let all = app.buttons["letters-all"]
        scrollTo(all, in: app)
        all.tap()
        closeParents()
        openMenu("learn-letters")
        XCTAssertTrue(app.buttons["learn-3"].waitForExistence(timeout: 5), "every letter must be back")
        goHome()
    }

    /// Out of a page of the parents' settings, to the home screen.
    private func closeParents() {
        let back = app.navigationBars.element(boundBy: app.navigationBars.count - 1).buttons.firstMatch
        if back.exists && back.label != "Kész" { back.tap() }
        let done = app.buttons["parent-done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "no way out of the parents' settings")
        done.tap()
        pause(0.5)
    }

    /// Home, the parents' sum, then the list of menu cards.
    private func openCardSettings() { openParents(category: "parent-cat-layout", row: "menu-cards") }

    /// Home, the parents' sum, then one page of the settings.
    private func openParents(category: String? = nil, row: String) {
        app.buttons["parent"].tap()
        let sum = app.staticTexts.matching(NSPredicate(format: "label CONTAINS ' + '")).firstMatch
        XCTAssertTrue(sum.waitForExistence(timeout: 5), "no parent sum")
        let parts = sum.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
        guard parts.count >= 2 else { return XCTFail("unreadable sum: \(sum.label)") }
        for digit in String(parts[0] + parts[1]) { app.buttons["key-\(digit)"].tap() }
        app.buttons["key-OK"].tap()
        if let category {
            let cat = app.buttons[category].firstMatch
            if !cat.waitForExistence(timeout: 3) {
                let cell = app.cells[category].firstMatch
                if cell.waitForExistence(timeout: 3) { cell.tap() }
            } else {
                cat.tap()
            }
            pause(0.3)
        }
        let page = app.buttons[row]
        scrollTo(page, in: app)
        page.tap()
        pause(0.5)
    }

    /// A sheet's invisible barrier: the fill stops at it, the drawing shows no line there.
    func testBarrier() {
        app.terminate()
        app.launchArguments = ["-test.barrier", "YES", "-test.noWelcome", "YES"]
        app.launch()
        let canvas = openSheet(mode: "mode-tapFill")
        pickColour(7)
        tap(canvas, (0.04, 0.20))
        pause(0.5)
        shot("21b-barrier")
    }

    /// Trace the picture: faint lines with dots, the rainbow pen goes over part of them.
    func testTracePicture() {
        let canvas = openSheet(mode: "mode-trace")
        shot("23-trace-empty")
        draw(canvas, tool: "tool-rainbow", from: (0.30, 0.30), to: (0.70, 0.35))
        draw(canvas, tool: "tool-rainbow", from: (0.70, 0.35), to: (0.60, 0.80))
        pause(0.5)
        shot("23b-trace-drawn")
    }

    /// Dot game on the first sheet: join every dot, then colour the picture.
    func testDots() {
        let canvas = openSheet(mode: "mode-dots")
        // Wait for the dots to appear instead of a fixed pause.
        var value = canvas.value as? String ?? ""
        for _ in 0..<20 where value.isEmpty {
            pause(0.5)
            value = canvas.value as? String ?? ""
        }
        let dots = value.split(separator: ";").compactMap { pair -> CGVector? in
            let c = pair.split(separator: ",")
            guard c.count == 2, let x = Double(c[0]), let y = Double(c[1]) else { return nil }
            return CGVector(dx: x, dy: y)
        }
        XCTAssertGreaterThanOrEqual(dots.count, 5, "no dots: \(value)")
        shot("23-dots-start")
        for (i, d) in dots.enumerated() {
            canvas.coordinate(withNormalizedOffset: d).tap()
            if i == dots.count / 2 { shot("24-dots-halfway") }
        }
        sleep(9) // the voice counts the dots again before the picture comes
        shot("25-dots-done")
        draw(canvas, tool: "tool-crayon", from: (0.40, 0.45), to: (0.60, 0.50))
        pause(0.5)
        shot("26-dots-colour")

        // Gallery: only finished pictures are there. Select two and delete them.
        app.buttons["done"].tap()
        let letter = app.buttons["word-letter-0"]
        if letter.waitForExistence(timeout: 5) { sleep(3); letter.tap() }
        sleep(9) // the party
        openGallery()
        let select = app.buttons["select"]
        XCTAssertTrue(select.waitForExistence(timeout: 5), "no select button")
        select.tap()
        app.buttons["art-0"].tap()
        if app.buttons["art-1"].exists { app.buttons["art-1"].tap() }
        pause(0.5)
        shot("27-gallery-select")
        app.buttons["delete-selected"].tap()
        pause(0.5)
        shot("28-gallery-delete-ask")
        app.buttons["delete-yes"].tap()
        sleep(2)
        shot("29-gallery-after")
    }

    /// Part game on the built-in sheet 1 (dog): it zooms to each part, and its dots join along the outline.
    func testParts() {
        let pick = app.buttons["mode-parts"]
        scrollTo(pick, in: app)
        XCTAssertTrue(pick.waitForExistence(timeout: 10), "no part game card")
        pick.tap()
        app.buttons["folder-basic"].tap()
        app.buttons["theme-hazi"].tap()
        let dog = app.buttons["sheet-0"]
        XCTAssertTrue(dog.waitForExistence(timeout: 150), "the dog is not in the part game list")
        shot("40-parts-picker")
        dog.tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        // The sheet's colour map makes the area map slower to build: wait until the first part shows its dots.
        for _ in 0..<40 where (canvas.value as? String ?? "").isEmpty { sleep(1) }
        sleep(2)
        var shown = 0
        for part in 0..<3 { // three parts are enough to prove the game; more only burn the 3 minute limit
            let value = canvas.value as? String ?? ""
            let dots = value.split(separator: ";").compactMap { pair -> CGVector? in
                let c = pair.split(separator: ",")
                guard c.count == 2, let x = Double(c[0]), let y = Double(c[1]) else { return nil }
                return CGVector(dx: x, dy: y)
            }
            if dots.isEmpty { break }
            shot("41-part-\(part)")
            for (i, d) in dots.enumerated() where i > 0 {
                canvas.coordinate(withNormalizedOffset: d).tap()
                if part == 0 && i == dots.count / 2 { shot("41-part-0-halfway") }
            }
            shown += 1
            sleep(2)
        }
        XCTAssertGreaterThanOrEqual(shown, 2, "fewer than 2 parts")
        sleep(2)
        shot("49-parts-done")
    }

    /// Pixel game: the heart. Swipe every row with the first colour, then again with the second.
    func testPixel() {
        let card = app.buttons["pixel"]
        scrollTo(card, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: 10), "no pixel card")
        card.tap()
        shot("31-pixel-list")
        app.buttons["pixel-0"].tap()
        let grid = app.descendants(matching: .any)["pixel-grid"]
        XCTAssertTrue(grid.waitForExistence(timeout: 5), "no pixel grid")
        shot("32-pixel-start")
        // A wrong shape only wiggles: row 2, column 1 is the second colour.
        grid.coordinate(withNormalizedOffset: cell(1, 2)).tap()
        for pass in 0..<2 {
            for row in 0..<10 {
                let start = grid.coordinate(withNormalizedOffset: cell(0, row))
                let end = grid.coordinate(withNormalizedOffset: cell(9, row))
                start.press(forDuration: 0.05, thenDragTo: end, withVelocity: pass == 0 ? 250 : 2500, thenHoldForDuration: 0.05)
                if pass == 0 && row == 4 { shot("33-pixel-halfway") }
            }
            pause(0.5)
            if pass == 0 { shot("34-pixel-first-colour") }
        }
        // The second colour went on with quick swipes: no square may stay open.
        XCTAssertEqual(grid.value as? String, "done", "a quick swipe left squares open")
        shot("35-pixel-party")
        sleep(5)
        shot("36-pixel-done")
        app.buttons["back"].firstMatch.tap()
        pause(0.5)
        shot("37-pixel-list-after")
        // Start again, so the next run begins from an empty heart.
        app.buttons["pixel-0"].tap()
        app.buttons["pixel-clear"].tap()
        app.buttons["pixel-clear-yes"].tap()

        // A shaded picture: 12 colours in two columns, the grid follows the butterfly's outline.
        app.buttons["back"].firstMatch.tap()
        pause(0.5)
        shot("38-pixel-list-groups")
        scrollTo(app.buttons["pixel-19"], in: app)
        app.buttons["pixel-19"].tap()
        pause(0.5)
        shot("39-pixel-12-colours")

        // Pinch zoom on the big grid; the reset button brings it back.
        let big = app.descendants(matching: .any)["pixel-grid"]
        big.pinch(withScale: 2.5, velocity: 1)
        pause(0.5)
        shot("39b-pixel-zoomed")
        let reset = app.buttons["pixel-zoom-reset"]
        XCTAssertTrue(reset.waitForExistence(timeout: 3), "no zoom reset button")
        reset.tap()
        pause(0.5)
        shot("39c-pixel-zoom-reset")
    }

    /// Learning: trace the digit 3 and count 3 things, trace the letter A.
    /// "Mennyi van?": tap every thing, then a wrong and the right number; a new round starts.
    func testCountGame() {
        let card = app.buttons["count-game"]
        scrollTo(card, in: app)
        card.tap()
        XCTAssertTrue(app.buttons["count-0"].waitForExistence(timeout: 5), "no things to count")
        pickLevel("count-level-0")
        shot("70-count-game-start")
        var total = 0
        while app.buttons["count-\(total)"].exists { total += 1 }
        let screen = app.windows.firstMatch.frame
        for id in ["count-0", "back"] {
            let f = app.buttons[id].firstMatch.frame
            XCTAssertTrue(screen.insetBy(dx: 4, dy: 4).contains(f), "\(id) is off the screen: \(f)")
        }
        for i in 0..<total {
            app.buttons["count-\(i)"].tap()
            pause(0.4)
        }
        shot("71-count-game-pick")
        let wrong = (1...10).first { $0 != total && app.buttons["count-pick-\($0)"].exists }
        if let wrong { app.buttons["count-pick-\(wrong)"].tap(); pause(0.3) }
        XCTAssertTrue(app.buttons["count-pick-\(total)"].exists, "right number missing")
        app.buttons["count-pick-\(total)"].tap()
        sleep(1)
        shot("72-count-game-party")
        sleep(6)
        XCTAssertTrue(app.buttons["count-0"].waitForExistence(timeout: 5), "no next round")
        // The biggest level still works, and the choice goes back to the smallest.
        pickLevel("count-level-2")
        pause(0.5)
        shot("73-count-game-10")
        pickLevel("count-level-0")
        pause(0.5)
        XCTAssertFalse(app.buttons["count-3"].exists, "at most 3 things on the first level")
        app.buttons["back"].firstMatch.tap()
    }

    /// Matching game: a wrong pair shakes, a right pair joins; three pairs start the next round.
    func testPairsGame() {
        let card = app.buttons["pairs-game"]
        scrollTo(card, in: app)
        card.tap()
        let first = app.descendants(matching: .any)["pairs-L-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5), "no matching cards")
        shot("90-pairs-start")
        func el(_ side: String, _ i: Int) -> XCUIElement { app.descendants(matching: .any)["pairs-\(side)-\(i)"] }
        let screen = app.windows.firstMatch.frame
        for id in ["pairs-L-0", "pairs-R-2", "back"] {
            let f = app.descendants(matching: .any)[id].firstMatch.frame
            XCTAssertTrue(screen.insetBy(dx: 4, dy: 4).contains(f), "\(id) is off the screen: \(f)")
        }
        // The back button sits top right.
        XCTAssertGreaterThan(app.buttons["back"].firstMatch.frame.midX, screen.midX, "back must be on the right")
        // Find the right partner of left card 0 by trying (a wrong try only shakes).
        var matched = 0
        for l in 0..<3 {
            for r in 0..<3 where el("L", l).value as? String == "open" && el("R", r).value as? String == "open" {
                el("L", l).tap()
                el("R", r).tap()
                pause(0.5)
                if l == 0 && matched == 0 { shot("91-pairs-after-try") }
                if el("L", l).value as? String == "done" { matched += 1; break }
            }
        }
        XCTAssertEqual(matched, 3, "all three pairs must be found by trying")
        shot("92-pairs-all-joined")
        // The next round comes by itself.
        let deadline = Date().addingTimeInterval(10)
        while el("L", 0).value as? String == "done" && Date() < deadline { pause(0.5) }
        XCTAssertEqual(el("L", 0).value as? String, "open", "no next round")
        shot("93-pairs-next")
        app.buttons["back"].firstMatch.tap()
    }

    /// Jigsaw: a wrong place sends the piece back, the right place keeps it; all four pieces end the puzzle.
    func testPuzzle() {
        let card = app.buttons["puzzle-game"]
        scrollTo(card, in: app)
        card.tap()
        XCTAssertTrue(app.buttons["puzzle-sheet-0"].waitForExistence(timeout: 5), "no pictures to pick")
        // The tiles show the sheets in their real colours, not only the lines.
        // They are painted one by one, in no fixed order, and a debug build needs seconds for each: wait for the first.
        let coloured = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'puzzle-sheet-' AND value == 'coloured'"))
        XCTAssertTrue(coloured.firstMatch.waitForExistence(timeout: 60), "no tile got its colours")
        pickLevel("puzzle-group-0")
        let easy = app.buttons["puzzle-sheet-0"].label
        pickLevel("puzzle-group-2")
        pause(0.5)
        XCTAssertNotEqual(app.buttons["puzzle-sheet-0"].label, easy, "the hard group must show other pictures")
        shot("94b-puzzle-hard")
        pickLevel("puzzle-group-0")
        shot("94-puzzle-pick")
        app.buttons["puzzle-surprise"].tap()
        let level = app.buttons["puzzle-level-open"]
        XCTAssertTrue(level.waitForExistence(timeout: 5), "no level button")
        pickLevel("puzzle-level-0")
        let board = app.descendants(matching: .any)["puzzle-board"].firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 40), "no puzzle board") // the colouring is slow in a debug build
        pause(0.5)
        shot("95-puzzle-start")
        func piece(_ i: Int) -> XCUIElement { app.descendants(matching: .any)["puzzle-piece-\(i)"].firstMatch }
        func drag(_ i: Int, to place: Int) {
            let to = board.coordinate(withNormalizedOffset: CGVector(dx: (Double(place % 3) + 0.5) / 3, dy: (Double(place / 3) + 0.5) / 3))
            piece(i).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.1, thenDragTo: to)
            pause(0.6)
        }
        // The helper picture goes away and comes back at a tap.
        let helper = app.buttons["puzzle-helper"]
        let before = helper.value as? String
        helper.tap()
        pause(0.4)
        XCTAssertNotEqual(helper.value as? String, before, "the helper button must switch the pale picture")
        shot("95b-puzzle-helper-off")
        helper.tap()
        pause(0.4)
        XCTAssertEqual(helper.value as? String, before, "the pale picture must come back")
        drag(0, to: 4)
        XCTAssertEqual(piece(0).value as? String, "wrong", "a wrong place must show the orange line")
        shot("95c-puzzle-wrong")
        let isBack = expectation(for: NSPredicate(format: "value == 'open'"), evaluatedWith: piece(0))
        wait(for: [isBack], timeout: 10) // it lies there with an orange line for a moment, then goes back to the tray
        pause(0.8) // it glides
        drag(0, to: 0)
        XCTAssertEqual(piece(0).value as? String, "done", "the right place must keep the piece")
        shot("96-puzzle-one-in")
        for i in 1..<9 { drag(i, to: i) }
        sleep(1)
        shot("97-puzzle-party")
        let next = app.buttons["puzzle-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "no next button after the party")
        shot("98-puzzle-done")
        pickLevel("puzzle-level-4")
        XCTAssertTrue(piece(23).waitForExistence(timeout: 40), "no 24 pieces on the hardest level")
        pause(0.5)
        shot("99-puzzle-24")
        pickLevel("puzzle-level-0")
    }

    /// From the menu to the pictures of the grown-up puzzle, through the parents' sum.
    private func openJigsaws() {
        let card = app.buttons["puzzle-game"]
        scrollTo(card, in: app)
        card.tap()
        let grownUp = app.buttons["puzzle-grown-up"]
        XCTAssertTrue(grownUp.waitForExistence(timeout: 5), "no way to the grown-up puzzle")
        shot("120-jigsaw-door")
        grownUp.tap()
        let sum = app.staticTexts["parent-sum"]
        XCTAssertTrue(sum.waitForExistence(timeout: 5), "no sum before the grown-up puzzle")
        let numbers = sum.label.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        for digit in String(numbers[0] + numbers[1]) { app.buttons["key-\(digit)"].tap() }
        app.buttons["key-OK"].tap()
    }

    /// Balázs, 2026-12-23: pieces did not go into the corners. Here the piece is held at its right side and pushed a
    /// little too far, so the finger ends over the tray. The piece must still snap into the corner.
    func testJigsawCorner() {
        openJigsaws()
        let first = app.buttons["jigsaw-sheet-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 10), "no pictures for the grown-up puzzle")
        pickLevel("jigsaw-level-0")
        pause(3)
        let sheet = first.label
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let board = app.descendants(matching: .any)["jigsaw-board"].firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 90), "no jigsaw board")
        XCTAssertEqual(board.label, sheet, "a tap must open the picture that was tapped")
        pause(1)
        let grid = (board.value as? String ?? "").split(separator: "x").compactMap { Int($0) }
        guard grid.count == 2 else { return XCTFail("no grid size") }
        let cols = grid[0], rows = grid[1]
        let count = app.staticTexts["jigsaw-count"]
        // testJigsaw may have started this puzzle before: its placed pieces are kept.
        guard let placed = Int(count.label.prefix { $0.isNumber }) else { return XCTFail("no piece count") }
        let tray = app.descendants(matching: .any)["jigsaw-tray"].firstMatch
        app.buttons["jigsaw-edges"].tap()
        pause(0.5)
        let corners = [cols - 1, cols * rows - 1].map { app.descendants(matching: .any)["jigsaw-tray-\($0)"].firstMatch }
        func seen() -> XCUIElement? { corners.first { $0.exists && tray.frame.insetBy(dx: -2, dy: -2).contains($0.frame) } }
        var tries = 0
        while seen() == nil, tries < 8 {
            tray.swipeUp(velocity: .slow)
            pause(0.4)
            tries += 1
        }
        guard let piece = seen() else { return XCTFail("no right corner piece in the tray") }
        let top = piece.identifier == "jigsaw-tray-\(cols - 1)"
        let width = board.frame.width / CGFloat(cols), height = board.frame.height / CGFloat(rows)
        let middle = board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // A finger drags the piece 40 points above itself. The simulator sometimes loses a drag, and then the piece is still in the tray.
        pause(0.6) // the tray may still roll, and a touch would only stop it
        tries = 0
        while piece.exists, tries < 3 {
            piece.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.5, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: 40)), withVelocity: .slow, thenHoldForDuration: 0.3)
            pause(0.6)
            tries += 1
        }
        XCTAssertFalse(piece.exists, "the corner piece did not leave the tray")
        XCTAssertEqual(count.label, "\(placed) / 48", "in the middle of the board a corner piece only lies")
        let grip = width * 0.4
        let corner = board.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: top ? 0 : 1))
            .withOffset(CGVector(dx: -width / 2 + grip + 30, dy: (top ? height / 2 : -height / 2) + 40))
        // Again only helps after a lost drag: a piece that moved but did not snap is no longer in the middle.
        tries = 0
        while count.label == "\(placed) / 48", tries < 3 {
            middle.withOffset(CGVector(dx: grip, dy: 0))
                .press(forDuration: 0.1, thenDragTo: corner, withVelocity: .slow, thenHoldForDuration: 0.3)
            pause(0.6)
            tries += 1
        }
        shot("129b-jigsaw-corner")
        XCTAssertEqual(count.label, "\(placed + 1) / 48", "a corner piece pushed a little too far must still snap")
    }

    /// The puzzle for grown-ups: behind the sum; an edge piece snaps in alone, an inner piece only beside a placed
    /// neighbour, and all is still there after leaving the puzzle.
    func testJigsaw() {
        openJigsaws()
        let first = app.buttons["jigsaw-sheet-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 10), "no pictures for the grown-up puzzle")
        pickLevel("jigsaw-level-0")
        pause(4)
        shot("121-jigsaw-pick")
        let sheet = first.label
        first.tap()
        let board = app.descendants(matching: .any)["jigsaw-board"].firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 90), "no jigsaw board") // slow in a debug build
        XCTAssertEqual(board.label, sheet, "a tap must open the picture that was tapped")
        pause(1)
        shot("122-jigsaw-start")
        let count = app.staticTexts["jigsaw-count"]
        XCTAssertEqual(count.label, "0 / 48")
        app.buttons["jigsaw-picture"].tap()
        let large = app.buttons["jigsaw-picture-large"]
        XCTAssertTrue(large.waitForExistence(timeout: 5), "the small picture must open large")
        pause(0.5)
        shot("122b-jigsaw-picture")
        large.tap()
        pause(0.6)
        XCTAssertFalse(large.exists, "a tap must close the large picture")
        let grid = (board.value as? String ?? "").split(separator: "x").compactMap { Int($0) }
        XCTAssertEqual(grid.count, 2, "no grid size")
        guard grid.count == 2 else { return }

        let tray = app.descendants(matching: .any)["jigsaw-tray"].firstMatch
        var cols = grid[0], rows = grid[1]
        func isEdge(_ n: Int) -> Bool { n % cols == 0 || n % cols == cols - 1 || n / cols == 0 || n / cols == rows - 1 }
        func steps(_ a: Int, _ b: Int) -> Int { abs(a % cols - b % cols) + abs(a / cols - b / cols) }
        /// The numbers of the pieces that show whole in the tray. One snapshot: asking about 100 pieces one by one takes minutes.
        func inTray() -> [Int] {
            guard let picture = try? tray.snapshot() else { return [] }
            let window = picture.frame.insetBy(dx: -2, dy: -2)
            func pieces(in part: XCUIElementSnapshot) -> [Int] {
                let own = part.identifier.hasPrefix("jigsaw-tray-") && window.contains(part.frame)
                    ? Int(part.identifier.dropFirst("jigsaw-tray-".count)) : nil
                return (own.map { [$0] } ?? []) + part.children.flatMap(pieces)
            }
            return pieces(in: picture)
        }
        /// Drags a piece from the tray to its place. A finger drags the piece 40 points above itself.
        func bringHome(_ n: Int) {
            let place = CGVector(dx: (Double(n % cols) + 0.5) / Double(cols), dy: (Double(n / cols) + 0.5) / Double(rows))
            let to = board.coordinate(withNormalizedOffset: place).withOffset(CGVector(dx: 0, dy: 40))
            app.descendants(matching: .any)["jigsaw-tray-\(n)"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.5, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
            pause(0.6)
        }
        app.buttons["jigsaw-edges"].tap()
        pause(0.5)
        // An edge piece that is no corner, and the inner piece beside it.
        func inner(of n: Int) -> Int? { [n - cols, n + cols, n - 1, n + 1].first { $0 >= 0 && $0 < cols * rows && steps($0, n) == 1 && !isEdge($0) } }
        XCTAssertTrue(inTray().allSatisfy(isEdge), "the edge button must show only edge pieces")
        guard let edge = inTray().first(where: { inner(of: $0) != nil }), let beside = inner(of: edge) else { return XCTFail("no edge piece in the tray") }
        bringHome(edge)
        XCTAssertEqual(count.label, "1 / 48", "an edge piece must find its place alone")
        shot("123-jigsaw-edges")
        app.buttons["jigsaw-edges"].tap()
        pause(0.5)
        guard let lonely = inTray().first(where: { !isEdge($0) && steps($0, edge) > 3 }) else { return XCTFail("no inner piece in the tray") }
        bringHome(lonely)
        XCTAssertEqual(count.label, "1 / 48", "an inner piece without a placed neighbour must not snap")
        var tries = 0
        while !inTray().contains(beside), tries < 12 {
            tray.swipeUp(velocity: .slow)
            pause(0.4)
            tries += 1
        }
        bringHome(beside)
        XCTAssertEqual(count.label, "2 / 48", "an inner piece must snap beside a placed neighbour")
        shot("123b-jigsaw-neighbour")
        board.pinch(withScale: 2.5, velocity: 2)
        XCTAssertTrue(app.buttons["jigsaw-zoom-out"].waitForExistence(timeout: 5), "two fingers must zoom the board")
        shot("124-jigsaw-zoom")
        app.buttons["jigsaw-zoom-out"].tap()
        pause(0.8)

        app.buttons["back"].firstMatch.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 10), "back must go to the pictures")
        pause(1)
        XCTAssertEqual(first.label, sheet, "the started puzzle must come first")
        shot("125-jigsaw-started")
        first.tap()
        XCTAssertTrue(board.waitForExistence(timeout: 90), "no jigsaw board the second time")
        XCTAssertEqual(count.label, "2 / 48", "the started puzzle must go on")
        XCUIDevice.shared.orientation = .portrait
        pause(1.5)
        shot("126-jigsaw-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        pause(1)
        app.buttons["back"].firstMatch.tap()
        pickLevel("jigsaw-level-2")
        first.tap()
        XCTAssertTrue(board.waitForExistence(timeout: 90), "no board with 192 pieces")
        pause(1)
        shot("127-jigsaw-192")
        cols = 16
        rows = 12
        if board.value as? String == "12x16" { swap(&cols, &rows) }
        XCTAssertGreaterThan(inTray().count, 20, "the narrow tray must show many of the small pieces")
        app.buttons["jigsaw-tray-open"].tap()
        pause(0.7)
        shot("128-jigsaw-tray-open")
        XCTAssertGreaterThan(inTray().count, 70, "the open tray must show many pieces")
        guard let rim = inTray().first(where: isEdge) else { return XCTFail("no edge piece in the open tray") }
        bringHome(rim)
        XCTAssertEqual(count.label, "1 / 192", "a piece from the open tray must reach the board")
        pause(1)
        XCTAssertGreaterThan(inTray().count, 70, "the open tray must come back")
        app.buttons["jigsaw-tray-open"].tap()
        pause(0.7)
        shot("129-jigsaw-192-one-in")
    }

    /// Memory cards: two different cards turn back, a pair stays up, all pairs bring a party and new cards.
    func testMemory() {
        let home = app.buttons["memory-game"]
        scrollTo(home, in: app)
        home.tap()
        let level = app.buttons["memory-level-open"]
        XCTAssertTrue(level.waitForExistence(timeout: 5), "no level button")
        pickLevel("memory-level-0")
        func card(_ i: Int) -> XCUIElement { app.descendants(matching: .any)["memory-card-\(i)"].firstMatch }
        XCTAssertTrue(card(7).waitForExistence(timeout: 10), "no eight cards")
        pause(0.5)
        shot("100-memory-start")
        let first = card(0).label
        guard let pair = (1..<8).first(where: { card($0).label == first }),
              let other = (1..<8).first(where: { $0 != pair }) else { return XCTFail("no pair on the board") }
        card(0).tap()
        card(other).tap()
        shot("101-memory-two-different")
        sleep(3)
        XCTAssertEqual(card(0).value as? String, "closed", "two different cards must turn back")
        card(0).tap()
        card(pair).tap()
        pause(0.6)
        XCTAssertEqual(card(0).value as? String, "done", "a pair must stay up")
        XCTAssertEqual(card(pair).value as? String, "done", "a pair must stay up")
        shot("102-memory-pair")
        var rest: [String: [Int]] = [:]
        for i in 1..<8 where i != pair { rest[card(i).label, default: []].append(i) }
        for i in rest.values.flatMap({ $0 }) { card(i).tap() }
        sleep(2)
        shot("103-memory-party")
        let closed = NSPredicate(format: "value == 'closed'")
        expectation(for: closed, evaluatedWith: card(0))
        waitForExpectations(timeout: 15)
        pickLevel("memory-level-3")
        XCTAssertTrue(card(19).waitForExistence(timeout: 5), "no 20 cards on the hardest level")
        pause(0.5)
        shot("104-memory-20")
        pickLevel("memory-level-0")
    }

    /// What comes next: a wrong lantern changes nothing, the right ones fill the string, a new pattern comes.
    func testWhatNext() {
        let home = app.buttons["next-game"]
        scrollTo(home, in: app)
        shot("110-next-card")
        home.tap()
        let string = app.descendants(matching: .any)["next-string"].firstMatch
        XCTAssertTrue(string.waitForExistence(timeout: 5), "no lantern string")
        pickLevel("next-level-0")
        pause(0.8)
        shot("111-next-start")
        func choice(_ value: String) -> XCUIElement? {
            (0..<3).map { app.buttons["next-choice-\($0)"] }.first { $0.exists && ($0.value as? String) == value }
        }
        let first = string.label
        XCTAssertEqual(string.value as? String, "6", "six lanterns must hang at the start")
        choice("wrong")?.tap()
        pause(0.8)
        XCTAssertEqual(string.value as? String, "6", "a wrong lantern must not hang")
        choice("right")?.tap()
        pause(1.0)
        XCTAssertEqual(string.value as? String, "7", "the right lantern must hang")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("112-next-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        // The rest, then the party, then the next pattern by itself. A tap the simulator missed is tried again.
        let deadline = Date().addingTimeInterval(60)
        while (string.value as? String) != "9" && Date() < deadline {
            choice("right")?.tap()
            pause(0.8)
        }
        pause(1.2)
        shot("113-next-lit")
        while string.label == first && Date() < deadline { pause(1.0) }
        XCTAssertNotEqual(string.label, first, "no next pattern")
        pickLevel("next-level-2")
        pause(0.8)
        shot("114-next-shapes")
        pickLevel("next-level-0")
    }

    /// Maze: the cat does not jump over walls; led along the right way it reaches the princess, and a new maze comes.
    func testMaze() {
        app.terminate()
        app.launchArguments = ["-test.noWelcome", "YES", "-test.mazeWay", "YES"]
        app.launch()
        let home = app.buttons["maze-game"]
        scrollTo(home, in: app)
        home.tap()
        let level = app.buttons["maze-level-open"]
        XCTAssertTrue(level.waitForExistence(timeout: 5), "no level button")
        pickLevel("maze-level-0")
        let board = app.descendants(matching: .any)["maze-board"].firstMatch
        let cat = app.descendants(matching: .any)["maze-cat"].firstMatch
        let wayText = app.descendants(matching: .any)["maze-way"].firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 5), "no maze")
        pause(0.5)
        shot("105-maze-start")
        func cells(_ text: String) -> [[Int]] {
            text.split(separator: " ").map { $0.split(separator: ",").compactMap { Int($0) } }
        }
        let size = (board.value as? String ?? "").split(separator: "x").compactMap { Int($0) }
        let way = cells(wayText.value as? String ?? "")
        guard size.count == 2, let goal = way.last, var at = cells(cat.value as? String ?? "").first else {
            return XCTFail("no way through the maze")
        }
        func point(_ c: [Int]) -> XCUICoordinate {
            board.coordinate(withNormalizedOffset: CGVector(dx: (Double(c[0]) + 0.5) / Double(size[0]),
                                                            dy: (Double(c[1]) + 0.5) / Double(size[1])))
        }
        if way.count > abs(goal[0] - at[0]) + abs(goal[1] - at[1]) {
            point(goal).tap()
            pause(0.3)
            XCTAssertEqual(cat.value as? String, "\(at[0]),\(at[1])", "the cat must not jump over a wall")
        }
        // The simulator sometimes loses a drag: then the same step is tried again.
        for (i, next) in way.enumerated() {
            for _ in 0..<3 where cat.value as? String != "\(next[0]),\(next[1])" {
                point(at).press(forDuration: 0.05, thenDragTo: point(next))
                pause(0.2)
            }
            if i == way.count / 2 { shot("106-maze-half") }
            at = next
        }
        let end = "\(goal[0]),\(goal[1])"
        XCTAssertEqual(cat.value as? String, end, "the cat must reach the princess")
        sleep(1)
        shot("107-maze-party")
        // A new maze: another way, or (the random maze can have the same way) the cat is back at the start.
        let first = way.map { "\($0[0]),\($0[1])" }.joined(separator: " ")
        let deadline = Date().addingTimeInterval(20)
        func isNew() -> Bool { wayText.value as? String != first || cat.value as? String != end }
        while !isNew(), Date() < deadline { pause(0.5) }
        XCTAssertTrue(isNew(), "no new maze after the party")
        pickLevel("maze-level-3")
        pause(0.5)
        XCTAssertEqual(board.value as? String, "13x9", "the hardest maze is 13 by 9")
        shot("108-maze-13x9")
        pickLevel("maze-level-0")
    }

    func testLearning() {
        shot("50-home-tasks")
        let numbers = app.buttons["learn-numbers"]
        scrollTo(numbers, in: app)
        numbers.tap()
        shot("51-numbers-list")
        app.buttons["learn-3"].tap()
        let board = app.descendants(matching: .any)["trace-board"]
        XCTAssertTrue(board.waitForExistence(timeout: 5), "no trace board")
        shot("52-trace-3-start")
        trace(board, halfwayShot: "53-trace-3-halfway")
        sleep(2)
        shot("54-count-start")
        // Nothing may sit half off the screen (the counting row once pushed the corner buttons out on a portrait iPad).
        let screen = app.windows.firstMatch.frame
        for id in ["count-0", "count-2", "back"] {
            let f = app.buttons[id].firstMatch.frame
            XCTAssertTrue(screen.insetBy(dx: 4, dy: 4).contains(f), "\(id) is off the screen: \(f) in \(screen)")
        }
        for i in 0..<3 {
            app.buttons["count-\(i)"].tap()
            pause(0.5)
        }
        shot("55-count-done")
        sleep(6)
        shot("56-trace-next-buttons")

        app.buttons["back"].firstMatch.tap()
        app.buttons["back"].firstMatch.tap()
        let letters = app.buttons["learn-letters"]
        scrollTo(letters, in: app)
        letters.tap()
        shot("57-letters-list")
        app.buttons["learn-0"].tap()
        let letterBoard = app.descendants(matching: .any)["trace-board"]
        XCTAssertTrue(letterBoard.waitForExistence(timeout: 5), "no trace board for A")
        trace(letterBoard, halfwayShot: "58-trace-a-halfway")
        sleep(2)
        shot("59-letter-word")
        sleep(6)

    }

    /// Colour by number on the sun, then the green check: the word card, then the party.
    func testNumbersAndWord() {
        let canvas = openSheet(mode: "mode-numbers")
        let value = waitForNumbers(canvas)
        let targets = value.split(separator: ";").compactMap { item -> (Int, CGVector)? in
            let parts = item.split(separator: "@")
            guard parts.count == 2, let n = Int(parts[0]) else { return nil }
            let c = parts[1].split(separator: ",")
            guard c.count == 2, let x = Double(c[0]), let y = Double(c[1]) else { return nil }
            return (n, CGVector(dx: x, dy: y))
        }
        XCTAssertGreaterThanOrEqual(targets.count, 2, "no numbers: \(value)")
        shot("61-numbers-start")
        // One wrong try first: the digit wiggles.
        if let first = targets.first {
            let wrong = app.buttons["number-\(first.0 % 5 + 1)"]
            if wrong.exists {
                wrong.tap()
                canvas.coordinate(withNormalizedOffset: first.1).tap()
            }
        }
        for (i, t) in targets.enumerated() {
            app.buttons["number-\(t.0)"].tap()
            canvas.coordinate(withNormalizedOffset: t.1).tap()
            if i == targets.count / 2 { shot("62-numbers-halfway") }
        }
        // The finished game goes straight to the normal finish: no painting on top, the word card comes by itself.
        shot("63-numbers-done")
        let card = app.buttons["word-letter-0"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "no word card")
        sleep(4)
        shot("64-word-card")
        app.buttons["word-letter-0"].tap()
        sleep(3)
        shot("65-word-party")
    }

    /// A half-done number picture goes on from the "Folytasd" card: the numbers are back, without the finished areas.
    func testNumbersContinue() {
        let canvas = openSheet(mode: "mode-numbers")
        let start = waitForNumbers(canvas).split(separator: ";")
        XCTAssertGreaterThanOrEqual(start.count, 4, "too few numbers")
        for item in start.prefix(2) {
            let parts = item.split(separator: "@")
            let c = parts[1].split(separator: ",")
            app.buttons["number-\(parts[0])"].tap()
            canvas.coordinate(withNormalizedOffset: CGVector(dx: Double(c[0]) ?? 0, dy: Double(c[1]) ?? 0)).tap()
        }
        sleep(3) // autosave
        app.buttons["home"].firstMatch.tap()
        let go = app.buttons["continue"]
        XCTAssertTrue(go.waitForExistence(timeout: 10), "no Folytasd card")
        go.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "Folytasd did not open the picture")
        let left = waitForNumbers(canvas).split(separator: ";")
        shot("68-numbers-continue")
        XCTAssertEqual(left.count, start.count - 2, "the number game did not go on where it stopped")
    }

    /// The easy colour by number folder: at most 4 colours; a picture left half way goes on with the same few numbers,
    /// and it ends by itself when the big areas are done.
    func testEasyNumbers() {
        openMenu("mode-numbers")
        let folder = app.buttons["folder-easy"]
        XCTAssertTrue(folder.waitForExistence(timeout: 10), "no Könnyű képek folder")
        pause(0.8)
        shot("easy-1-folders")
        folder.tap()
        let sheet = app.buttons["sheet-0"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "the easy folder shows no sheets")
        pause(0.8)
        shot("easy-2-sheets")
        sheet.tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        func targets() -> [(number: String, at: CGVector)] {
            waitForNumbers(canvas).split(separator: ";").compactMap { item in
                let parts = item.split(separator: "@")
                let c = parts.last?.split(separator: ",").compactMap { Double($0) } ?? []
                return parts.count == 2 && c.count == 2 ? (String(parts[0]), CGVector(dx: c[0], dy: c[1])) : nil
            }
        }
        func colour(_ t: (number: String, at: CGVector)) {
            app.buttons["number-\(t.number)"].tap()
            canvas.coordinate(withNormalizedOffset: t.at).tap()
        }
        let start = targets()
        XCTAssertGreaterThanOrEqual(start.count, 3, "too few numbers")
        XCTAssertLessThanOrEqual(Set(start.map(\.number)).count, 4, "too many colours for an easy picture")
        shot("easy-3-start")
        colour(start[0])
        sleep(3) // autosave
        app.buttons["home"].firstMatch.tap()
        let go = app.buttons["continue"]
        XCTAssertTrue(go.waitForExistence(timeout: 10), "no Folytasd card")
        go.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "Folytasd did not open the picture")
        let left = targets()
        XCTAssertEqual(left.count, start.count - 1, "the easy game did not go on as the easy game")
        for t in left { colour(t) }
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline, canvas.exists, !app.buttons["word-letter-0"].exists { pause(0.5) }
        shot("easy-4-done")
        XCTAssertTrue(!canvas.exists || app.buttons["word-letter-0"].exists, "game did not finish")
    }

    /// The third folder, Kabalák: it opens the mascot sheets at once, and a sheet can be coloured by number.
    func testMascotSheets() {
        let pick = app.buttons["mode-numbers"]
        scrollTo(pick, in: app)
        XCTAssertTrue(pick.waitForExistence(timeout: 10), "no numbers card")
        pick.tap()
        let folder = app.buttons["folder-mascots"]
        XCTAssertTrue(folder.waitForExistence(timeout: 10), "no Kabalák folder")
        pause(0.8)
        shot("kabala-1-folders")
        folder.tap()
        let sheet = app.buttons["sheet-0"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "the Kabalák folder shows no sheets")
        pause(0.8)
        shot("kabala-2-sheets")
        sheet.tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        XCTAssertFalse(waitForNumbers(canvas).isEmpty, "no numbers on the mascot sheet")
        shot("kabala-3-numbers")
    }

    /// Colour by number on the built-in sheet 7 (sheep) (many small parts): every part gets a number, and all of them can be coloured.
    func testNumbersAllParts() {
        let pick = app.buttons["mode-numbers"]
        scrollTo(pick, in: app)
        XCTAssertTrue(pick.waitForExistence(timeout: 10), "no numbers card")
        pick.tap()
        app.buttons["folder-basic"].tap()
        app.buttons["theme-hazi"].tap()
        app.buttons["sheet-6"].tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        let value = waitForNumbers(canvas)
        let targets = value.split(separator: ";").compactMap { item -> (Int, CGVector)? in
            let parts = item.split(separator: "@")
            guard parts.count == 2, let n = Int(parts[0]) else { return nil }
            let c = parts[1].split(separator: ",")
            guard c.count == 2, let x = Double(c[0]), let y = Double(c[1]) else { return nil }
            return (n, CGVector(dx: x, dy: y))
        }
        XCTAssertGreaterThanOrEqual(targets.count, 6, "too few numbered parts: \(value)")
        shot("66-numbers-all-parts-start")
        for t in targets {
            app.buttons["number-\(t.0)"].tap()
            canvas.coordinate(withNormalizedOffset: t.1).tap()
        }
        shot("67-numbers-all-parts-done")
        // The game ends by itself: the word card or the party shows and the picture closes (no normal tools).
        var ended = false
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline {
            if app.buttons["word-letter-0"].exists || !canvas.exists {
                ended = true
                break
            }
            pause(0.5)
        }
        XCTAssertTrue(ended, "game did not finish")
    }

    /// Colour by number: after one number is done and another is picked, the veil follows the new number
    /// (only its open areas are light) and the finished areas keep their colour.
    func testNumbersVeilSwitch() {
        let pick = app.buttons["mode-numbers"]
        scrollTo(pick, in: app)
        XCTAssertTrue(pick.waitForExistence(timeout: 10), "no numbers card")
        pick.tap()
        app.buttons["folder-basic"].tap()
        app.buttons["theme-hazi"].tap()
        app.buttons["sheet-6"].tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        let value = waitForNumbers(canvas)
        let targets = value.split(separator: ";").compactMap { item -> (Int, CGVector)? in
            let parts = item.split(separator: "@")
            guard parts.count == 2, let n = Int(parts[0]) else { return nil }
            let c = parts[1].split(separator: ",")
            guard c.count == 2, let x = Double(c[0]), let y = Double(c[1]) else { return nil }
            return (n, CGVector(dx: x, dy: y))
        }
        let numbers = Array(Set(targets.map(\.0))).sorted()
        XCTAssertGreaterThanOrEqual(numbers.count, 2, "need two numbers: \(value)")
        func veil(_ pick: Int, open: Int, done: Int, _ why: String) {
            let want = "veil pick=\(pick) open=\(open) done=\(done)"
            let ok = (0..<10).contains { _ in
                if canvas.label == want { return true }
                sleep(1)
                return false
            }
            XCTAssertTrue(ok, "\(why): wanted '\(want)', got '\(canvas.label)'")
        }
        let first = numbers[0], second = numbers[1]
        let firstAreas = targets.filter { $0.0 == first }
        let secondAreas = targets.filter { $0.0 == second }
        app.buttons["number-\(first)"].tap()
        veil(first, open: firstAreas.count, done: 0, "start")
        shot("68-veil-first")
        for t in firstAreas { canvas.coordinate(withNormalizedOffset: t.1).tap() }
        // The pick moves on by itself or by the child: either way the veil must follow the new number.
        app.buttons["number-\(second)"].tap()
        veil(second, open: secondAreas.count, done: firstAreas.count, "after switching")
        shot("69-veil-second")
    }

    /// Hearts on the sheet cards, the favourites row, and no mosaic folder outside colour by number.
    func testFavourites() {
        openMenu("mode-free")
        let folder = app.buttons["folder-basic"]
        XCTAssertTrue(folder.waitForExistence(timeout: 10), "no folder card")
        folder.tap()
        let hazi = app.buttons["theme-hazi"]
        XCTAssertTrue(hazi.waitForExistence(timeout: 10), "no Háziállatok folder")
        hazi.tap()
        let heart = app.buttons["heart-1"]
        XCTAssertTrue(heart.waitForExistence(timeout: 10), "no heart")
        heart.tap()
        // The favourites row slides in above the grid and moves it down: tap the next heart once it stands still.
        XCTAssertTrue(app.buttons["fav-sheet-0"].waitForExistence(timeout: 5), "no favourites row")
        pause(1)
        app.buttons["heart-3"].tap()
        XCTAssertTrue(app.buttons["fav-sheet-1"].waitForExistence(timeout: 5),
                      "no second favourite (a sheet opened instead: \(app.descendants(matching: .any)["canvas"].exists))")
        shot("70-favourites")
        app.buttons["fav-heart-0"].tap() // empties the first favourite
        XCTAssertFalse(app.buttons["fav-sheet-1"].waitForExistence(timeout: 2), "heart did not empty")
        shot("70b-favourite-removed")
        // Mosaics are only in colour by number (Balázs, 2026-12-29).
        app.buttons["back"].tap()
        XCTAssertTrue(app.buttons["theme-hazi"].waitForExistence(timeout: 10), "no topic folders")
        XCTAssertFalse(app.buttons["theme-hazi-mozaik"].exists, "a mosaic folder in free colouring")
        XCTAssertFalse(app.buttons["theme-hazi-rejtett-mozaik"].exists, "the hidden pictures in free colouring")
    }

    /// Hidden pictures of colour by number: every area has a digit and no veil shows the figure; when all are done, the
    /// drawing shows.
    func testHiddenPictures() {
        openMenu("mode-numbers")
        let folder = app.buttons["folder-hidden"]
        XCTAssertTrue(folder.waitForExistence(timeout: 10), "no Rejtett képek folder")
        shot("hidden-1-folders")
        folder.tap()
        let sheet = app.buttons["sheet-4"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "no hidden pictures")
        pause(0.8)
        shot("hidden-2-sheets")
        sheet.tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        let targets = waitForNumbers(canvas).split(separator: ";").compactMap { item -> (number: String, at: CGVector)? in
            let parts = item.split(separator: "@")
            let c = parts.last?.split(separator: ",").compactMap { Double($0) } ?? []
            return parts.count == 2 && c.count == 2 ? (String(parts[0]), CGVector(dx: c[0], dy: c[1])) : nil
        }
        XCTAssertGreaterThanOrEqual(targets.count, 60, "areas without a digit give the figure away")
        XCTAssertTrue(canvas.label.hasPrefix("hidden "), "the veil shows the figure: \(canvas.label)")
        shot("hidden-3-start")
        var filled = 0
        var missed: [String] = []
        for (i, number) in Array(Set(targets.map(\.number))).sorted().enumerated() {
            pause(0.6) // the used-up number leaves the column: its neighbours move
            app.buttons["number-\(number)"].tap()
            for t in targets where t.number == number {
                canvas.coordinate(withNormalizedOffset: t.at).tap()
                filled += 1
                // The label counts the done areas; after the last one it stays as it is.
                if filled < targets.count, !canvas.label.hasSuffix("done=\(filled)") {
                    pause(0.5)
                    if !canvas.label.hasSuffix("done=\(filled)") {
                        missed.append("\(filled): \(t.number)@\(t.at.dx),\(t.at.dy) [\(canvas.label)]")
                        filled -= 1
                    }
                }
            }
            if i == 0 { shot("hidden-4-first-colour") }
        }
        XCTAssertEqual(missed, [], "areas that took no colour, of \(targets.count)")
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline, canvas.exists, !app.buttons["word-letter-0"].exists { pause(0.5) }
        shot("hidden-5-done")
        XCTAssertTrue(!canvas.exists || app.buttons["word-letter-0"].exists, "game did not finish")
    }

    /// Portrait iPad: the board is as wide as the screen, tools in one row at the bottom.
    func testPortraitBoard() {
        XCUIDevice.shared.orientation = .portrait
        pause(1.5)
        XCTAssertTrue(app.buttons["parent"].isHittable, "the parents' gear is cut off on the standing home screen")
        shot("70-portrait-home")
        let canvas = openSheet(mode: "mode-free")
        XCTAssertTrue(app.buttons["tool-eraser"].isHittable, "tool row cut off")
        XCTAssertTrue(app.buttons["colour-button"].isHittable, "colour button cut off")
        shot("70-portrait-board")
        app.buttons["colour-button"].tap()
        shot("70b-portrait-colours")
        app.buttons["swatch-4"].tap()
        _ = canvas
    }

    /// The mirror drawing menu: three cards; X6 opens white paper with the kaleidoscope already on (#27).
    func testMirrorMenu() {
        let menu = app.buttons["mirror-menu"]
        scrollTo(menu, in: app)
        menu.tap()
        XCTAssertTrue(app.buttons["mirror-6"].waitForExistence(timeout: 5), "no X6 card")
        shot("69-mirror-menu")
        app.buttons["mirror-6"].tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        draw(canvas, tool: "tool-marker", from: (0.52, 0.42), to: (0.62, 0.20))
        draw(canvas, tool: "tool-glitter", from: (0.55, 0.30), to: (0.70, 0.38))
        pause(0.5)
        shot("69b-mirror-x6")
    }

    /// Blank black paper with mirror drawing, then a scratch picture.
    func testPaperAndScratch() {
        let paper = app.buttons["paper"]
        scrollTo(paper, in: app)
        paper.tap()
        shot("66-paper-picker")
        app.buttons["paper-black"].tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        app.buttons["mirror"].tap()
        draw(canvas, tool: "tool-glitter", from: (0.10, 0.20), to: (0.40, 0.70))
        draw(canvas, tool: "tool-rainbow", from: (0.15, 0.80), to: (0.45, 0.30))
        app.buttons["tool-stamp"].tap()
        app.buttons["sticker-1"].tap()
        let a = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.10, dy: 0.50))
        a.press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.55)))
        pause(0.5)
        shot("67-paper-mirror")
        // Blank paper goes on to X4, then X6: a kaleidoscope of six copies round the middle.
        app.buttons["mirror"].tap()
        draw(canvas, tool: "tool-brush", from: (0.55, 0.15), to: (0.70, 0.35))
        app.buttons["mirror"].tap()
        draw(canvas, tool: "tool-marker", from: (0.52, 0.42), to: (0.62, 0.30))
        draw(canvas, tool: "tool-spray", from: (0.56, 0.48), to: (0.66, 0.44))
        pause(0.5)
        shot("67b-paper-kaleidoscope")
        app.buttons["back"].firstMatch.tap()
        pause(0.5)

        let scratch = app.buttons["scratch"]
        scrollTo(scratch, in: app)
        scratch.tap()
        playOnePicture()
        let board = app.descendants(matching: .any)["scratch-board"]
        if !board.waitForExistence(timeout: 10) { print("SCRATCHDEBUG", app.debugDescription) }
        XCTAssertTrue(board.exists, "no scratch board")
        app.buttons["scratch-tool-night"].tap()
        app.buttons["scratch-size-1"].tap()
        shot("68-scratch-start")
        // Rows close enough to clear almost all of the cover: the picture counts as found only at 75%.
        for row in 0..<24 {
            let y = 0.01 + Double(row) * 0.043
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: y))
                .press(forDuration: 0.02, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 1.0, dy: y)))
            if row == 8 { shot("69-scratch-halfway") }
        }
        sleep(2)
        shot("70-scratch-done")
        let next = app.buttons["scratch-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "the picture was not found")
        // Each tool has its own cover and mark; what is gone stays gone when the tool changes.
        next.tap()
        XCTAssertTrue(board.waitForExistence(timeout: 30), "no second scratch board")
        app.buttons["scratch-size-2"].tap()
        for (i, tool) in ["sand", "snow", "mud", "fog"].enumerated() {
            app.buttons["scratch-tool-\(tool)"].tap()
            let y = 0.12 + Double(i) * 0.2
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: y))
                .press(forDuration: 0.05, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: y + 0.05)))
            pause(0.3)
            shot("70-scratch-tool-\(i + 1)-\(tool)")
        }
        // The cover grows back where nobody rubs; the first level turns it off again.
        pickLevel("scratch-growth-2")
        pause(14)
        shot("70-scratch-grown")
        pickLevel("scratch-growth-0")
        app.buttons["scratch-tool-night"].tap()
        app.buttons["scratch-size-1"].tap()
    }

    /// Kincskeresés: rubbing the whole cover off finds the five things, they fly to the shelf, then comes the next scene.
    func testTreasure() {
        openMenu("scratch")
        let treasure = app.buttons["scratch-mode-treasure"]
        XCTAssertTrue(treasure.waitForExistence(timeout: 10), "no button for the hidden things")
        treasure.tap()
        let board = app.descendants(matching: .any)["treasure-board"].firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 10), "no treasure board")
        let shelf = app.descendants(matching: .any)["treasure-shelf"].firstMatch
        XCTAssertEqual(shelf.value as? String, "0", "the shelf is not empty")
        app.buttons["scratch-tool-snow"].tap()
        app.buttons["scratch-size-2"].tap()
        shot("150-treasure-start")
        for row in 0..<13 {
            let y = 0.03 + Double(row) * 0.078
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: y))
                .press(forDuration: 0.02, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: y)))
            if row == 6 { shot("151-treasure-halfway") }
        }
        let next = app.buttons["treasure-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "not all five were found: \(shelf.value ?? "")")
        XCTAssertEqual(shelf.value as? String, "5")
        shot("152-treasure-done")
        XCUIDevice.shared.orientation = .portrait
        pause(1.5)
        // The first tap may be lost: the iPad still turns on a slow cloud Mac, or the party takes it (a tap closes it).
        // A second lost tap is a real fault.
        let empty = NSPredicate(format: "value == '0'")
        next.tap()
        if XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: empty, object: shelf)], timeout: 6) != .completed {
            shot("152b-treasure-tap-lost")
            next.tap()
        }
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: empty, object: shelf)], timeout: 6), .completed,
                       "the shelf keeps the old things")
        XCTAssertTrue(board.exists, "no next treasure board")
        shot("153-treasure-portrait")
        for id in ["scratch-mode-picture", "back"] {
            let button = app.buttons[id].firstMatch
            XCTAssertTrue(button.isHittable, "\(id) is not reachable on a standing iPad")
            XCTAssertTrue(app.frame.contains(button.frame), "\(id) is cut off: \(button.frame)")
        }
        XCUIDevice.shared.orientation = .landscapeLeft
        pause(1.5)
        // The way to play is remembered: back to the one picture for the other tests.
        app.buttons["scratch-mode-picture"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["scratch-board"].waitForExistence(timeout: 30), "the one picture did not come back")
        app.buttons["scratch-tool-night"].tap()
        app.buttons["scratch-size-1"].tap()
    }

    /// Letter hunt: the asked letter hides five times; a wrong one wiggles, the right ones feed the cat, the next letter comes.
    func testLetterHunt() {
        let card = app.buttons["letter-hunt"]
        scrollTo(card, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: 10), "no letter hunt card")
        shot("80-hunt-card")
        card.tap()
        let target = app.descendants(matching: .any)["hunt-target"]
        XCTAssertTrue(target.waitForExistence(timeout: 5), "no asked letter")
        let first = target.label
        pause(0.5)
        shot("81-hunt-start")
        // One query for all: asked one by one, a letter that is eaten in between has no value any more and fails the test.
        func spots(_ value: String) -> XCUIElementQuery {
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH 'hunt-spot-' AND value == %@", value))
        }
        XCTAssertEqual(spots("target").count, 5, "the asked letter must hide five times")
        XCTAssertEqual(spots("other").count, 9, "nine other letters must hide")
        spots("other").firstMatch.tap()
        pause(0.6)
        XCTAssertEqual(spots("target").count, 5, "a wrong letter must change nothing")
        spots("target").firstMatch.tap()
        shot("82-hunt-cookie")
        pause(1.5)
        shot("83-hunt-one-eaten")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("84-hunt-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        // The rest, then the party, then the next letter by itself. A tap the simulator missed is tried again.
        let deadline = Date().addingTimeInterval(90)
        while target.label == first && Date() < deadline {
            let left = spots("target").firstMatch
            if left.exists { left.tap() } else { pause(1.0) }
        }
        XCTAssertNotEqual(target.label, first, "no next letter")
        pause(1.0)
        shot("85-hunt-next")
    }

    /// Colour mixing: a colour the painting does not need changes nothing; the five asked ones finish it, then the next painting comes.
    func testColourMix() {
        let recipes = ["narancssárga": ["red", "yellow"], "zöld": ["yellow", "blue"], "lila": ["red", "blue"], "rózsaszín": ["red", "white"],
                       "világossárga": ["yellow", "white"], "világoskék": ["blue", "white"], "bordó": ["red", "black"],
                       "olajzöld": ["yellow", "black"], "sötétkék": ["blue", "black"], "szürke": ["white", "black"],
                       // three different paints
                       "barna": ["red", "yellow", "blue"], "barackszínű": ["red", "yellow", "white"], "rozsdabarna": ["red", "yellow", "black"],
                       "halványlila": ["red", "blue", "white"], "sötétlila": ["red", "blue", "black"], "mályvaszínű": ["red", "white", "black"],
                       "mentazöld": ["yellow", "blue", "white"], "sötétzöld": ["yellow", "blue", "black"], "homokszínű": ["yellow", "white", "black"],
                       "szürkéskék": ["blue", "white", "black"],
                       // two doses of one paint
                       "narancspiros": ["red", "yellow", "red"], "málnaszínű": ["red", "blue", "red"], "ibolyakék": ["blue", "red", "blue"],
                       "sötét rózsaszín": ["red", "white", "red"], "halvány rózsaszín": ["white", "red", "white"], "meggypiros": ["red", "black", "red"],
                       "sötétbordó": ["black", "red", "black"], "almazöld": ["yellow", "blue", "yellow"], "kékeszöld": ["blue", "yellow", "blue"],
                       "krémszínű": ["white", "yellow", "white"], "mustársárga": ["yellow", "black", "yellow"], "égszínkék": ["blue", "white", "blue"],
                       "halványkék": ["white", "blue", "white"], "tengerkék": ["blue", "black", "blue"], "sötétszürke": ["black", "white", "black"]]
        openMenu("colour-mix")
        let target = app.descendants(matching: .any)["mix-target"]
        XCTAssertTrue(target.waitForExistence(timeout: 5), "no asked colour")
        func filled() -> String { target.value as? String ?? "" }
        func mix(_ pots: [String]) { for pot in pots { app.buttons["mix-pot-\(pot)"].tap() } }
        func wait(for value: String, _ why: String) {
            let deadline = Date().addingTimeInterval(20)
            while filled() != value && Date() < deadline { pause(0.3) }
            XCTAssertEqual(filled(), value, why)
        }
        pickLevel("mix-level-0")   // the level is remembered
        pause(0.5)
        shot("86-mix-start")
        // Red twice stays red: no painting needs it.
        mix(["red", "red"])
        pause(7)
        XCTAssertEqual(filled(), "0", "plain red must fill nothing")
        for n in 1...5 {
            guard let pots = recipes[target.label] else { return XCTFail("unknown colour \(target.label)") }
            mix(pots)
            if n == 1 { shot("87-mix-pouring") }
            if n == 3 {
                XCUIDevice.shared.orientation = .portrait
                sleep(2)
                shot("88-mix-portrait")
            }
            wait(for: "\(n)", "colour \(n) did not fill its part")
            if n == 3 {
                XCUIDevice.shared.orientation = .landscapeLeft
                sleep(2)
            }
            if n == 5 { shot("89-mix-done") }
            pause(1.6)
        }
        wait(for: "0", "no next painting after the party")
        shot("90-mix-next")
        // The harder levels take three doses. Two colours each.
        for level in 1...2 {
            pickLevel("mix-level-\(level)")
            wait(for: "0", "level \(level) did not start a new painting")
            for n in 1...2 {
                guard let pots = recipes[target.label], pots.count == 3 else { return XCTFail("level \(level): \(target.label)") }
                mix(pots)
                if n == 1 { shot("91-mix-level\(level)-pouring") }
                wait(for: "\(n)", "level \(level): colour \(n) did not fill its part")
                pause(1.6)
            }
            shot("92-mix-level\(level)")
        }
        pickLevel("mix-level-0")
    }

    /// Sticker scene: a finished drawing is cut out, pulled onto the background, scaled, mirrored and pulled back;
    /// another background keeps its own figures; the green "done" saves the scene in Kész rajzok.
    func testStickerScene() {
        let canvas = openSheet(mode: "mode-free")
        app.buttons["colour-button"].tap()
        pause(0.4)
        app.buttons["swatch-4"].tap()
        app.buttons["tool-bucket"].tap()
        for at in [(0.5, 0.35), (0.5, 0.75), (0.05, 0.05)] as [(CGFloat, CGFloat)] { tap(canvas, at); pause(0.4) }
        app.buttons["done"].tap()
        let letter = app.buttons["word-letter-0"]
        if letter.waitForExistence(timeout: 5) { sleep(3); letter.tap() }
        sleep(9) // the party
        goHome()
        openMenu("sticker-scene")

        func tray(_ i: Int) -> XCUIElement { app.descendants(matching: .any)["scene-tray-\(i)"].firstMatch }
        let first = tray(5) // her drawing comes after the two mascots, the tree, the house and the flower
        XCTAssertTrue(first.waitForExistence(timeout: 10), "no figure in the tray")
        let figures = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'scene-figure-'"))
        let figure = figures.firstMatch
        func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        app.buttons["scene-background-1"].tap()
        // Cutting the drawing takes a while in a debug build.
        let cut = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == 'ready'"), object: first)
        XCTAssertEqual(XCTWaiter().wait(for: [cut], timeout: 60), .completed, "the drawing was not cut out")
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05, thenDragTo: at(0.5, 0.45))
        pause(0.5)
        XCTAssertEqual(figures.count, 1, "the pull must put one figure on the scene")
        shot("130-scene-sea")
        func height() -> Int { Int((figure.value as? String ?? "").split(separator: " ").first ?? "") ?? 0 }
        let start = height()
        app.buttons["scene-bigger"].tap()
        XCTAssertGreaterThan(height(), start, "the plus button must make it bigger")
        app.buttons["scene-smaller"].tap()
        app.buttons["scene-flip"].tap()
        XCTAssertTrue((figure.value as? String ?? "").hasSuffix("mirrored"), "the mirror button must turn it")
        figure.pinch(withScale: 1.8, velocity: 1.5) // app.pinch lands left of the middle, beside the figure
        pause(0.5)
        XCTAssertGreaterThan(height(), start, "two fingers must make it bigger")
        shot("131-scene-scaled")

        app.buttons["scene-background-0"].tap()
        XCTAssertEqual(figures.count, 0, "the forest must start empty")
        for _ in 0..<2 { first.tap(); pause(0.6) }
        XCTAssertEqual(figures.count, 2, "a tap in the tray must put a figure on the scene")
        for i in [0, 3] { tray(i).tap(); pause(0.6) }
        XCTAssertEqual(figures.count, 4, "a mascot and the house must be in the tray beside her drawing")
        shot("132-scene-forest")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("133-scene-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        app.buttons["scene-done"].tap()
        sleep(2)
        shot("134-scene-party")
        sleep(9)

        // The bin asks first, then only the forest is empty.
        app.buttons["scene-clear"].tap()
        pause(0.6)
        shot("134b-scene-clear")
        app.buttons["scene-clear-no"].tap()
        pause(0.6)
        XCTAssertEqual(figures.count, 4, "no must keep the figures")
        app.buttons["scene-clear"].tap()
        pause(0.6)
        app.buttons["scene-clear-yes"].tap()
        pause(0.6)
        XCTAssertEqual(figures.count, 0, "the bin must empty the forest")
        XCTAssertFalse(app.buttons["scene-clear"].exists, "an empty scene needs no bin")

        app.buttons["scene-background-1"].tap()
        XCTAssertEqual(figures.count, 1, "the sea must keep its figure")
        let f = figure.frame, whole = app.frame
        at(f.midX / whole.width, f.midY / whole.height).press(forDuration: 0.05, thenDragTo: at(0.5, 0.92))
        pause(0.5)
        XCTAssertEqual(figures.count, 0, "back in the tray it must leave the scene")
        openGallery()
        pause(1)
        XCTAssertTrue(app.buttons["art-1"].waitForExistence(timeout: 5), "the scene is not in Kész rajzok")
        shot("135-scene-gallery")
    }

    /// Aquarium: white animals until she has her own; the food is eaten; a sheet from the tray is coloured and comes back
    /// into the water; a tap in the tray takes it out and lets it in; it is still there when the game opens again.
    func testAquarium() {
        executionTimeAllowance = 300 // it takes 190 to 210 s, and a slow Mac needs more than the usual 4 minutes
        openMenu("aquarium")
        let water = app.descendants(matching: .any)["aquarium-water"].firstMatch
        XCTAssertTrue(water.waitForExistence(timeout: 10), "no water")
        func state() -> [String] { (water.value as? String ?? "").split(separator: " ").map(String.init) }
        func wait(_ seconds: Double, _ why: String, _ ok: ([String]) -> Bool) {
            let deadline = Date().addingTimeInterval(seconds)
            while !(state().count == 4 && ok(state())) && Date() < deadline { pause(0.3) }
            XCTAssertTrue(state().count == 4 && ok(state()), "\(why): \(state())")
        }
        // Cutting the sheets takes a while in a debug build.
        wait(60, "three white animals must swim") { $0[0] == "3" && $0[2] == "white" }
        shot("140-aquarium-white")
        app.buttons["aquarium-food"].tap()
        wait(5, "the jar must drop food") { (Int($0[1]) ?? 0) > 0 }
        pause(2)
        shot("141-aquarium-food")

        // Two animals: one with the bucket all over, one half done.
        for (n, sheet) in ["viz-01-hal", "viz-02b-teknos"].enumerated() {
            app.buttons["aquarium-mine"].tap()
            // With no drawing yet the tray shows the white sheets at once.
            if n > 0 { app.buttons["aquarium-new"].tap() }
            let tile = app.buttons["aquarium-sheet-\(sheet)"]
            for _ in 0..<4 where !(tile.exists && tile.isHittable) { app.buttons["aquarium-sheet-viz-10-gombahal"].swipeLeft() }
            if n == 0 { shot("142-aquarium-sheets") }
            tile.tap()
            let canvas = app.descendants(matching: .any)["canvas"]
            XCTAssertTrue(canvas.waitForExistence(timeout: 15), "the drawing screen did not open")
            app.buttons["colour-button"].tap()
            pause(0.4)
            app.buttons["swatch-\(4 + n * 3)"].tap()
            app.buttons["tool-bucket"].tap()
            // The areas are found in the background; before that a tap paints nothing. That can take many seconds in a debug
            // build on a busy Mac (issue 160), so tap until the first paint is there.
            let undo = app.buttons["undo"], ready = Date().addingTimeInterval(60)
            repeat { tap(canvas, (0.5, 0.5)); pause(1) } while !undo.isEnabled && Date() < ready
            XCTAssertTrue(undo.isEnabled, "the bucket must paint the animal")
            for _ in 0..<5 where undo.isEnabled { undo.tap(); pause(0.4) }
            tap(canvas, (0.04, 0.05))
            pause(0.6)
            XCTAssertFalse(undo.isEnabled, "the background must take no paint")
            for at in [(0.5, 0.5), (0.2, 0.5), (0.8, 0.4)] as [(CGFloat, CGFloat)] { tap(canvas, at); pause(0.4) }
            app.buttons["done"].tap()
            // No letter card and no party on the way: the water comes back at once.
            XCTAssertTrue(app.buttons["aquarium-food"].waitForExistence(timeout: 8), "the aquarium must come back at once")
            XCTAssertFalse(app.buttons["word-letter-0"].exists, "no letter card from the aquarium")
            wait(60, "the coloured animal must be in the water") { $0[0] == "\(n + 1)" && $0[2] == "own" }
            pause(0.8)
            shot("143-aquarium-new-\(n)")
        }

        app.buttons["aquarium-mine"].tap()
        let first = app.buttons["aquarium-drawing-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5), "her drawing is not in the tray")
        pause(2)
        shot("144-aquarium-tray")
        first.tap()
        XCTAssertEqual(first.value as? String, "out", "a tap must take it out")
        wait(5, "it must leave the water") { $0[0] == "1" }
        // The last one out too: the white ones come, so the tank is never empty.
        let second = app.buttons["aquarium-drawing-1"]
        second.tap()
        wait(20, "an empty tank must get the white animals") { $0[0] == "3" && $0[2] == "white" }
        shot("144b-aquarium-white-again")
        second.tap()
        first.tap()
        wait(20, "a second tap must let them in") { $0[0] == "2" && $0[2] == "own" }
        pause(4)
        app.buttons["aquarium-mine"].tap()
        // A finger held in the water calls them.
        water.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).press(forDuration: 3)
        shot("145-aquarium-called")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        app.buttons["aquarium-food"].tap()
        pause(3)
        shot("146-aquarium-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        app.buttons["back"].firstMatch.tap()
        pause(1)
        openMenu("aquarium")
        wait(30, "they must still be there") { $0[0] == "2" && $0[2] == "own" }
        // One of them pulled onto the bin goes for good; it swims, so more than one try may be needed.
        let k = min(app.frame.width, app.frame.height) / 768
        let bin = CGVector(dx: 1 - 66 * k / app.frame.width, dy: 156 * k / app.frame.height)
        for _ in 0..<8 where state().first == "2" {
            let at = (state().last ?? "").split(separator: ",").compactMap { Double($0) }
            guard at.count == 2 else { pause(1); continue }
            water.coordinate(withNormalizedOffset: CGVector(dx: at[0] / 1000, dy: at[1] / 1000))
                .press(forDuration: 0.1, thenDragTo: water.coordinate(withNormalizedOffset: bin))
            pause(1)
        }
        wait(5, "the bin must take one animal") { $0[0] == "1" && $0[2] == "own" }
        shot("147-aquarium-binned")
        app.buttons["back"].firstMatch.tap()
        pause(1)
        openMenu("aquarium")
        wait(30, "the one in the bin must stay away") { $0[0] == "1" && $0[2] == "own" }
        app.buttons["aquarium-mine"].tap()
        XCTAssertTrue(app.buttons["aquarium-drawing-0"].waitForExistence(timeout: 5), "the other drawing must stay in the tray")
        XCTAssertFalse(app.buttons["aquarium-drawing-1"].exists, "the one in the bin must leave the tray too")
    }

    /// Firkalény: a scribble gets eyes and wakes in the meadow, a tap makes it jump, and it is still there when the game opens again.
    func testScribblePet() {
        openMenu("scribble-pet")
        let paper = app.descendants(matching: .any)["pet-paper"].firstMatch
        XCTAssertTrue(paper.waitForExistence(timeout: 10), "no paper")
        func on(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { paper.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        func line(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat) { on(x, y).press(forDuration: 0.05, thenDragTo: on(u, v)) }
        XCTAssertFalse(app.buttons["pet-done"].exists, "nothing to wake yet")
        shot("170-pet-empty")
        // A closed four-sided body.
        app.buttons["pet-colour-5"].tap()
        line(0.3, 0.2, 0.68, 0.24)
        line(0.68, 0.24, 0.64, 0.66)
        line(0.64, 0.66, 0.34, 0.68)
        app.buttons["pet-colour-0"].tap()
        line(0.34, 0.68, 0.3, 0.2)
        XCTAssertEqual(paper.value as? String, "4 0", "four lines must be on the paper")
        XCTAssertTrue(app.buttons["pet-done"].waitForExistence(timeout: 5), "a scribble can wake")
        let part = { (id: String) in self.app.descendants(matching: .any)["pet-part-\(id)"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)) }
        part("eyes").press(forDuration: 0.05, thenDragTo: on(0.48, 0.38))
        part("horns").press(forDuration: 0.05, thenDragTo: on(0.48, 0.2))
        part("arms").tap()
        pause(0.5)
        XCTAssertEqual(paper.value as? String, "4 3", "three parts must be on the scribble")
        shot("171-pet-parts")
        app.buttons["pet-undo"].tap()
        pause(0.3)
        XCTAssertEqual(paper.value as? String, "4 2", "undo must take the arms off")
        part("arms").tap()
        app.buttons["pet-done"].tap()
        let pet = app.descendants(matching: .any)["pet-figure-0"].firstMatch
        XCTAssertTrue(pet.waitForExistence(timeout: 10), "no creature in the meadow")
        pause(2)
        shot("172-pet-meadow")
        for _ in 0..<4 where pet.value as? String == "0" {
            // On the element itself a tap is refused: the board under it takes the touch.
            let f = pet.frame, whole = app.frame
            app.coordinate(withNormalizedOffset: CGVector(dx: f.midX / whole.width, dy: f.midY / whole.height)).tap()
            shot("173-pet-jump")
            pause(0.5)
        }
        XCTAssertNotEqual(pet.value as? String, "0", "a tap must make it jump")
        // A second one, only an open line: legs, eyes and mouth come by themselves.
        app.buttons["pet-new"].tap()
        XCTAssertTrue(paper.waitForExistence(timeout: 5), "the pencil must bring a new paper")
        XCTAssertEqual(paper.value as? String, "0 0", "the new paper must be empty")
        line(0.2, 0.5, 0.8, 0.3)
        XCTAssertTrue(app.buttons["pet-done"].waitForExistence(timeout: 5), "an open line can wake too")
        app.buttons["pet-done"].tap()
        pause(3)
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("174-pet-portrait")
        app.buttons["pet-new"].tap()
        shot("175-pet-paper-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        goHome()
        openMenu("scribble-pet")
        XCTAssertTrue(app.descendants(matching: .any)["pet-figure-1"].firstMatch.waitForExistence(timeout: 10), "the creatures must stay in the meadow")
        shot("176-pet-again")
        // A creature dragged onto the bin goes; the other one stays.
        let bin = app.descendants(matching: .any)["pet-bin"].firstMatch
        XCTAssertTrue(bin.waitForExistence(timeout: 5), "no bin in the meadow")
        pause(2)
        let figures = { self.app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'pet-figure-'")).count }
        let before = figures()
        for _ in 0..<4 where figures() == before {
            let f = app.descendants(matching: .any)["pet-figure-0"].firstMatch.frame, whole = app.frame, b = bin.frame
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: f.midX / whole.width, dy: f.midY / whole.height))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: b.midX / whole.width, dy: b.midY / whole.height))
            from.press(forDuration: 0.1, thenDragTo: to)
            pause(1)
        }
        XCTAssertEqual(figures(), before - 1, "the bin must take one creature")
        shot("177-pet-binned")
        // A tap on the bin asks first; Törlés takes every creature and brings a new paper.
        let b = bin.frame, whole = app.frame
        app.coordinate(withNormalizedOffset: CGVector(dx: b.midX / whole.width, dy: b.midY / whole.height)).tap()
        let yes = app.buttons["pet-clear-yes"]
        XCTAssertTrue(yes.waitForExistence(timeout: 5), "a tap on the bin must ask")
        shot("178-pet-clear-ask")
        yes.tap()
        XCTAssertTrue(paper.waitForExistence(timeout: 5), "after the bin a new paper must come")
        XCTAssertEqual(figures(), 0, "the bin must take every creature")
    }

    /// Balloon game: a wrong balloon changes nothing, the asked ones pop and free their chicks, then the hen asks for the next.
    func testBalloons() {
        let card = app.buttons["balloon-game"]
        scrollTo(card, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: 10), "no balloon card")
        shot("120-balloon-card")
        card.tap()
        let letters = app.buttons["balloon-level-0"]
        XCTAssertTrue(letters.waitForExistence(timeout: 5), "no level buttons")
        letters.tap()
        // Three speeds; a tap beside the panel changes nothing.
        let speed = app.buttons["balloon-speed-open"]
        for i in [2, 1, 0] {
            let before = speed.value as? String
            pickLevel("balloon-speed-\(i)", shot: i == 2 ? "120b-balloon-speeds" : nil)
            if i != 2 { XCTAssertNotEqual(speed.value as? String, before, "another speed must show on the button") }
        }
        let kept = speed.value as? String
        speed.tap()
        XCTAssertTrue(app.buttons["balloon-speed-1"].waitForExistence(timeout: 3), "no speed cards")
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        pause(0.4)
        XCTAssertFalse(app.buttons["balloon-speed-1"].exists, "a tap beside the panel must close it")
        XCTAssertEqual(speed.value as? String, kept, "a tap beside the panel must not change the speed")
        let target = app.descendants(matching: .any)["balloon-target"].firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 5), "no asked letter")
        let first = target.label
        XCTAssertTrue(app.descendants(matching: .any)["balloon-11"].firstMatch.exists, "nine asked balloons and three others")
        shot("121-balloon-start")
        // A balloon that is well inside the sky: not under the top buttons, not behind the hill.
        func balloon(_ value: String) -> XCUIElement? {
            let screen = app.windows.firstMatch.frame
            return (0..<12).map { app.descendants(matching: .any)["balloon-\($0)"].firstMatch }.first {
                guard $0.exists, ($0.value as? String) == value else { return false }
                let y = $0.frame.midY
                return y > screen.height * 0.2 && y < screen.height * 0.62
            }
        }
        balloon("other")?.tap()
        pause(2.0)
        XCTAssertEqual(target.value as? String, "0", "a wrong balloon must free no chick")
        let deadline = Date().addingTimeInterval(120)
        while (target.value as? String) == "0" && Date() < deadline {
            if let asked = balloon("target") { asked.tap(); shot("122-balloon-pop") }
            pause(1.8)
        }
        XCTAssertNotEqual(target.value as? String, "0", "no chick came home")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("123-balloon-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        while target.label == first && Date() < deadline {
            if let asked = balloon("target") { asked.tap() } else { pause(0.5) }
        }
        XCTAssertNotEqual(target.label, first, "the hen does not ask for the next letter")
        shot("124-balloon-next")
        app.buttons["balloon-level-1"].tap()
        pause(1.0)
        shot("125-balloon-digits")
    }

    /// The dress-up game: only a drag puts a garment on, one of the same kind takes its place, a tap on her takes it
    /// off, a coat goes over a dress or trousers, the weather changes the background, the round arrow undresses her. The tick
    /// keeps the picture in Kész rajzok; then she stands in the background and the next girl waits, also the next time.
    func testDressUp() {
        executionTimeAllowance = 480 // it takes a little over 4 minutes
        openMenu("dress-up")
        let girl = app.descendants(matching: .any)["dress-girl"].firstMatch
        XCTAssertTrue(girl.waitForExistence(timeout: 5), "no girl")
        func worn() -> Set<String> { Set((girl.value as? String ?? "").split(separator: ",").map(String.init)) }
        func on(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { girl.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        /// Opens the right part of the tray, then puts the garment on.
        func wear(_ id: String, _ shelf: String) {
            app.buttons["dress-shelf-\(shelf)"].tap()
            let thing = app.buttons["dress-\(id)"]
            XCTAssertTrue(thing.waitForExistence(timeout: 3), "no \(id) in the tray")
            thing.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.1, thenDragTo: on(0.5, 0.6))
            pause(0.3)
        }
        /// A tap on what she wears, in the tray, takes it off.
        func off(_ id: String, _ shelf: String) {
            app.buttons["dress-shelf-\(shelf)"].tap()
            app.buttons["dress-\(id)"].tap()
            pause(0.3)
        }
        shot("100-dress-start")
        // Every weather button changes the whole background; a second tap brings the room back.
        let room = meanColour()
        var seen = [room]
        for weather in ["sun", "rain", "snow"] {
            app.buttons["dress-weather-\(weather)"].tap()
            pause(1)
            let now = meanColour()
            for before in seen {
                XCTAssertGreaterThan(zip(now, before).map { abs($0 - $1) }.reduce(0, +), 8, "\(weather) does not change the background")
            }
            seen.append(now)
        }
        app.buttons["dress-weather-snow"].tap()
        pause(1)
        XCTAssertLessThan(zip(meanColour(), room).map { abs($0 - $1) }.reduce(0, +), 8, "the room does not come back")
        app.buttons["dress-dresssummer"].tap()
        pause(0.5)
        XCTAssertEqual(worn(), [], "a tap must not put it on")
        wear("dresssummer", "clothes")
        wear("hatstraw", "hats")
        shot("100a-dress-jewels")
        app.buttons["dress-shelf-clothes"].tap()
        pause(0.5)
        XCTAssertEqual(worn(), ["dresssummer", "hatstraw"], "a drag puts it on")
        app.buttons["dress-rain"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.1, thenDragTo: on(0.5, 0.6))
        pause(0.5)
        XCTAssertEqual(worn(), ["dresssummer", "rain", "hatstraw"], "a drag puts the coat on over the dress")
        on(0.5, 0.12).tap()
        pause(0.5)
        XCTAssertEqual(worn(), ["dresssummer", "rain"], "a tap on the hat takes it off")
        wear("dungarees", "clothes")
        pause(0.5)
        XCTAssertEqual(worn(), ["rain", "dungarees"], "the coat must stay on over the trousers")
        shot("100b-dress-coat-trousers")
        wear("wellies", "shoes")
        app.buttons["dress-weather-rain"].tap()
        pause(1)
        shot("101-dress-rain")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("102-dress-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        app.buttons["dress-done"].tap()
        // Right after a turn the simulator can miss a tap (one more try), or be so slow that she is out and back between two looks.
        let outside = app.descendants(matching: .any)["dress-outside"].firstMatch
        let friends = app.descendants(matching: .any)["dress-friends"].firstMatch
        func behind() -> [String] { (friends.value as? String ?? "").split(separator: "|").map(String.init) }
        func wentOut() -> Bool { outside.waitForExistence(timeout: 5) || !behind().isEmpty }
        if !wentOut() { app.buttons["dress-done"].tap() }
        XCTAssertTrue(wentOut(), "she does not go out")
        pause(1.5)
        shot("103-dress-outside")
        XCTAssertTrue(app.buttons["dress-done"].waitForExistence(timeout: 20), "she does not come back")
        XCTAssertEqual(worn(), [], "the next girl must wait undressed")
        XCTAssertEqual(behind(), ["0:dungarees,rain,wellies:0"], "the finished girl is not in the background")
        app.buttons["dress-weather-rain"].tap() // back to the room
        // Skirts have their own tab and combine with tops; jeans take the place of a skirt.
        wear("pinkskirt", "skirts")
        wear("sweater", "tops")
        XCTAssertEqual(worn(), ["pinkskirt", "sweater"], "a skirt and a jumper must stay on together")
        wear("jeans", "tops")
        XCTAssertEqual(worn(), ["jeans", "sweater"], "jeans must take the place of a skirt")
        wear("denimshorts", "tops")
        XCTAssertEqual(worn(), ["denimshorts", "sweater"], "shorts must take the place of jeans")
        wear("rainbowshorts", "tops")
        XCTAssertEqual(worn(), ["rainbowshorts", "sweater"], "rainbow shorts must take the place of denim shorts")
        // Dragging a garment off her takes it off too.
        on(0.5, 0.42).press(forDuration: 0.1, thenDragTo: on(0.15, 0.85))
        pause(0.5)
        XCTAssertEqual(worn(), ["rainbowshorts"], "dragging the sweater off must take it off")
        // Trousers, a top, a hairband under a hat and all the jewellery go together; a dress takes the place of the top only.
        for (id, shelf) in [("jeans", "tops"), ("sweater", "tops"), ("hairband", "hats"), ("hatstraw", "hats"), ("beads", "jewels"), ("bracelet", "jewels")] {
            wear(id, shelf)
        }
        XCTAssertEqual(worn(), ["jeans", "sweater", "hairband", "hatstraw", "beads", "bracelet"], "all of them must stay on")
        shot("103b-dress-trousers-jewels")
        for (id, shelf) in [("roundglasses", "glasses"), ("fairywings", "back"), ("basket", "bags"), ("balloon", "held"), ("wand", "held"), ("skates", "shoes")] {
            wear(id, shelf)
        }
        XCTAssertEqual(worn(), ["jeans", "sweater", "hairband", "hatstraw", "beads", "bracelet", "roundglasses", "fairywings", "basket", "wand", "skates"],
                       "glasses, wings, a bag and one thing in the hand go together; the wand takes the place of the balloon")
        shot("103c-dress-everything")
        on(0.81, 0.43).tap()
        pause(0.5)
        XCTAssertFalse(worn().contains("wand"), "a tap on the star takes the wand off")
        on(0.86, 0.35).tap()
        pause(0.5)
        XCTAssertFalse(worn().contains("fairywings"), "a tap on a wing takes the wings off")
        for id in ["roundglasses", "basket", "skates"] {
            off(id, ["roundglasses": "glasses", "basket": "bags", "skates": "shoes"][id] ?? "")
        }
        wear("dresssummer", "clothes")
        XCTAssertEqual(worn(), ["jeans", "dresssummer", "hairband", "hatstraw", "beads", "bracelet"], "the dress takes the place of the jumper")
        wear("dungarees", "clothes")
        XCTAssertEqual(worn(), ["dungarees", "hairband", "hatstraw", "beads", "bracelet"], "dungarees take the place of dress and jeans")
        // A hairstyle and a colour go together; another one takes the place of the first, a second tap, or a tap on her own, brings her own hair back.
        for id in ["hairloose", "hairbuns", "tintblue", "tintpink"] { wear(id, "hair") }
        XCTAssertEqual(worn(), ["dungarees", "hairband", "hatstraw", "beads", "bracelet", "hairbuns", "tintpink"], "one hairstyle and one hair colour")
        shot("103d-dress-hair")
        off("tintpink", "hair")
        wear("hairbob", "hair")
        XCTAssertEqual(worn(), ["dungarees", "hairband", "hatstraw", "beads", "bracelet"], "she must get her own hair back")
        app.buttons["dress-again"].tap()
        pause(0.5)
        for (id, other, shelf) in [("gown", "cape", "back"), ("tshirt", "balloon", "held"), ("tutu", "ballet", "shoes")] {
            if id == "tshirt" { wear("leggings", "tops") }
            wear(id, id == "tshirt" ? "tops" : "clothes")
            wear(other, shelf)
            app.buttons["dress-done"].tap()
            let out = app.descendants(matching: .any)["dress-outside"].firstMatch
            XCTAssertTrue(out.waitForExistence(timeout: 5), "she does not go out")
            pause(1)
            out.tap()
            XCTAssertTrue(app.buttons["dress-done"].waitForExistence(timeout: 5), "a tap does not bring her back")
        }
        XCTAssertEqual(behind().map { $0.prefix(1) }, ["0", "1", "2", "3"], "every girl must look different")
        // Socks go under trousers and shoes; shoes that show her foot take their place.
        for (id, shelf) in [("starsocks", "shoes"), ("bearsweater", "tops"), ("redpants", "tops")] { wear(id, shelf) }
        shot("103e-dress-socks")
        wear("maryjanes", "shoes")
        XCTAssertEqual(worn(), ["starsocks", "bearsweater", "redpants", "maryjanes"], "socks go with shoes")
        wear("sandals", "shoes")
        XCTAssertEqual(worn(), ["bearsweater", "redpants", "sandals"], "sandals take the place of socks")
        app.buttons["dress-again"].tap()
        pause(0.5)
        wear("pyjamas", "clothes")
        wear("coat", "clothes")
        wear("hairloose", "hair")
        wear("tintpurple", "hair")
        app.buttons["dress-weather-snow"].tap()
        pause(1)
        shot("104-dress-friends")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("105-dress-friends-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        openGallery()
        XCTAssertTrue(app.buttons["art-3"].waitForExistence(timeout: 5), "the four pictures are not in Kész rajzok")
        shot("106-dress-gallery")
        goHome()
        openMenu("dress-up")
        XCTAssertTrue(girl.waitForExistence(timeout: 5), "no girl the second time")
        XCTAssertEqual(worn(), ["pyjamas", "coat", "hairloose", "tintpurple"], "the outfit is not kept")
        XCTAssertEqual(behind().count, 4, "the finished girls are not kept")
        // A finger moves a finished girl; over the bin she goes, and the others stay where they are.
        let screen = app.frame
        func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { // a point of the lying design, 1080 x 810, in the middle of the screen
            let k = min(screen.width / 1080, screen.height / 810)
            return app.coordinate(withNormalizedOffset: CGVector(dx: 0.5 + (x - 540) * k / screen.width, dy: 0.5 + (y - 405) * k / screen.height))
        }
        at(290, 345).press(forDuration: 0.1, thenDragTo: at(230, 300))
        pause(0.5)
        XCTAssertTrue(behind().first?.split(separator: ":").count == 4, "a finger must move her: \(behind()), screen \(screen), stage \(friends.frame), worn \(worn())")
        shot("107-dress-moved")
        at(952, 365).press(forDuration: 0.1, thenDragTo: at(1018, 580))
        pause(0.5)
        XCTAssertEqual(behind().count, 3, "the bin must take her")
        shot("108-dress-bin")
        app.buttons["dress-again"].tap()
        pause(0.5)
        XCTAssertEqual(worn(), [], "the arrow must undress her")
        XCTAssertEqual(behind().count, 3, "the first tap on the arrow leaves the finished girls")
        app.buttons["dress-again"].tap()
        pause(0.5)
        XCTAssertEqual(behind(), [], "the second tap must send them away")
    }

    /// The drawn railway: a shaky line becomes a track, a bunny gets on the train, the train stops at a tree (also on a
    /// turned iPad), a line of the same colour that touches the track is joined to it,
    /// undo and bin work, and everything is still there the next time.
    func testRailway() {
        openMenu("railway")
        let board = app.descendants(matching: .any)["rail-board"].firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 5), "no railway board")
        /// Tracks, things, stops, animals on the trains.
        func counts() -> [Int] { (board.value as? String ?? "").split(separator: "/").compactMap { Int($0) } }
        func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { board.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        func line(_ a: XCUICoordinate, _ b: XCUICoordinate) { a.press(forDuration: 0.05, thenDragTo: b); pause(1.2) }
        XCTAssertEqual(counts(), [0, 0, 0, 0])
        shot("140-rail-start")
        app.buttons["rail-paint-5"].tap()
        line(at(0.2, 0.3), at(0.75, 0.35))
        XCTAssertEqual(counts().first, 1, "the line did not become a track")
        // From the end of the track: it gets longer, it is still one track.
        line(at(0.75, 0.35), at(0.6, 0.7))
        XCTAssertEqual(counts().first, 1, "the line from the end must make the track longer")
        shot("141-rail-longer")
        // The bunny shows by itself what the animals are for.
        let coming = Date().addingTimeInterval(10)
        while counts().dropFirst().first == 0 && Date() < coming { pause(0.3) }
        XCTAssertEqual(counts().dropFirst().first, 1, "the bunny did not come out of the tray by itself")
        let tree = app.descendants(matching: .any)["rail-kind-4"].firstMatch
        tree.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.1, thenDragTo: at(0.3, 0.45))
        pause(0.5)
        XCTAssertEqual(counts().dropFirst().first, 2, "the tree does not stand beside the track")
        let deadline = Date().addingTimeInterval(40)
        while counts().last == 0 && Date() < deadline { pause(0.3) }
        XCTAssertEqual(counts().last, 1, "the bunny did not get on the train")
        pause(1)
        shot("142-rail-stop")
        line(at(0.47, 0.6), at(0.47, 0.33))
        XCTAssertEqual(Array(counts().prefix(2)), [1, 2], "a line of the same colour that touches the track must be joined to it")
        XCTAssertEqual(counts().last, 1, "the bunny must stay on the train of the joined track")
        shot("142b-rail-joined")
        app.buttons["rail-paint-0"].tap()
        line(at(0.2, 0.62), at(0.42, 0.72))
        XCTAssertEqual(counts().first, 2, "a line beside the track must be a second track")
        XCUIDevice.shared.orientation = .portrait
        pause(1.5)
        XCTAssertEqual(Array(counts().prefix(2)), [2, 2], "something was lost when the iPad turned")
        shot("143-rail-portrait")
        let before = counts()[2], turned = Date().addingTimeInterval(45)
        while counts()[2] == before && Date() < turned { pause(0.3) }
        XCTAssertGreaterThan(counts()[2], before, "the train does not stop at the tree on the turned iPad")
        XCUIDevice.shared.orientation = .landscapeLeft
        pause(1.5)
        app.buttons["rail-clear"].tap()
        pause(0.4)
        XCTAssertEqual(Array(counts().prefix(2)), [0, 0], "the bin must take everything away")
        app.buttons["rail-undo"].tap()
        pause(0.4)
        XCTAssertEqual(Array(counts().prefix(2)), [2, 2], "undo must bring everything back")
        app.buttons["rail-undo"].tap()
        pause(0.4)
        XCTAssertEqual(Array(counts().prefix(2)), [1, 2], "the second undo must take the second track away")
        shot("144-rail-undo")
        app.buttons["back"].tap()
        openMenu("railway")
        XCTAssertTrue(board.waitForExistence(timeout: 5), "no railway board the second time")
        XCTAssertEqual(Array(counts().prefix(2)), [1, 2], "the track and the animals must still be there")
        shot("145-rail-again")
    }

    /// The story: what the child colours is kept on the later pages, a page turns back, and after the end the book is white again.
    func testStory() {
        openMenu("story")
        openStory("star")
        func touch(_ x: CGFloat, _ y: CGFloat) { touchStory(x, y) }
        func wait(for value: String, _ why: String) { waitStory(for: value, why) }
        func turn(_ id: String) { app.buttons[id].tap() }
        wait(for: "1/0", "the story does not start on page 1")
        shot("130-story-start")
        turn("story-next")
        wait(for: "2/0", "page 2 did not come")
        app.buttons["story-paint-7"].tap()
        touch(410, 180) // left stripe
        wait(for: "2/1", "the balloon was not coloured")
        app.buttons["story-paint-2"].tap()
        touch(545, 90) // middle stripe
        app.buttons["story-paint-4"].tap()
        touch(660, 150) // right stripe
        app.buttons["story-paint-0"].tap()
        touch(545, 190) // heart
        wait(for: "2/4", "four parts of the balloon must be coloured")
        shot("131-story-balloon")
        app.buttons["story-paint-1"].tap()
        touch(545, 596) // basket
        wait(for: "2/5", "the basket was not coloured")
        turn("story-next")
        wait(for: "3/5", "page 3 did not come")
        shot("132-story-flying")
        turn("story-prev")
        wait(for: "2/5", "the page did not turn back")
        turn("story-next")
        wait(for: "3/5", "page 3 did not come again")
        turn("story-next")
        wait(for: "4/5", "page 4 did not come")
        app.buttons["story-paint-6"].tap()
        touch(560, 400) // body of the whale
        app.buttons["story-paint-5"].tap()
        touch(830, 262) // tail
        wait(for: "4/7", "the whale was not coloured")
        shot("133-story-whale")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("134-story-portrait")
        app.buttons["story-paint-7"].tap()
        touch(430, 505) // belly
        wait(for: "4/8", "colouring does not work on a standing iPad")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        turn("story-next")
        wait(for: "5/8", "page 5 did not come")
        shot("135-story-whale-helps")
        turn("story-next")
        wait(for: "6/8", "page 6 did not come")
        app.buttons["story-paint-2"].tap()
        touch(520, 425) // face of the star
        touch(520, 160) // top tip
        wait(for: "6/10", "the star was not coloured")
        shot("136-story-star")
        turn("story-next")
        wait(for: "7/10", "the last page did not come")
        shot("137-story-end")
        turn("story-again")
        wait(for: "1/0", "the story did not start again")
        app.buttons["back"].tap()
        waitCover("star", for: "10", "the cover lost the child's colours when the story started again")
    }

    /// The shelf, lying and standing, and three of its books.
    func testStoryShelf() {
        openMenu("story")
        XCTAssertTrue(app.buttons["story-book-star"].waitForExistence(timeout: 5), "no books on the shelf")
        pause(0.8)
        shot("140-story-shelf")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("141-story-shelf-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        readBooks([("snow", 570, 148), ("rain", 504, 249), ("dragon", 600, 451)], firstShot: 142)
    }

    /// The other books. A test of its own: all seven in one ran out of its time on a busy cloud Mac.
    func testStoryBooks() {
        openMenu("story")
        readBooks([("train", 361, 413), ("butterfly", 560, 251), ("egg", 575, 340), ("chameleon", 590, 220)], firstShot: 145)
        pause(0.8)
        shot("149-story-shelf-own-colours")
    }

    /// Each book opens from the shelf, takes a colour at a point of its second page, turns to its last page, and has the colour on its cover.
    private func readBooks(_ books: [(id: String, x: CGFloat, y: CGFloat)], firstShot: Int) {
        for (n, book) in books.enumerated() {
            openStory(book.id)
            waitStory(for: "1/0", "\(book.id) does not start on page 1")
            app.buttons["story-next"].tap()
            waitStory(for: "2/0", "\(book.id): page 2 did not come")
            app.buttons["story-paint-\(n)"].tap()
            touchStory(book.x, book.y)
            waitStory(for: "2/1", "\(book.id): nothing was coloured")
            for p in 3...7 {
                app.buttons["story-next"].tap()
                waitStory(for: "\(p)/1", "\(book.id): page \(p) did not come")
                if p == 5 { shot("\(firstShot + n)-story-\(book.id)") }
            }
            XCTAssertTrue(app.buttons["story-again"].exists, "\(book.id): no button to start again")
            app.buttons["back"].tap()
            waitCover(book.id, for: "1", "\(book.id): the cover does not have the child's colour")
        }
    }

    /// The colour of the door decides which world opens; another colour opens another one, a white door the snow.
    func testStoryDoor() {
        openMenu("story")
        openStory("door")
        waitStory(for: "1/0", "the story does not start on page 1")
        app.buttons["story-next"].tap()
        waitStory(for: "2/0", "page 2 did not come")
        shot("150-story-door")
        func open(_ parts: Int, _ world: String) {
            app.buttons["story-next"].tap()
            waitStory(for: "3/\(parts)", "page 3 did not come")
            XCTAssertTrue(storyPage.label.contains(world), "behind the door: \(storyPage.label), not \(world)")
        }
        open(0, "hófödte domb")
        for (paint, world) in [(6, "csillagos ég"), (0, "tűzhányó")] {
            app.buttons["story-prev"].tap()
            waitStory(for: "2/\(paint == 6 ? 0 : 1)", "the page did not turn back")
            app.buttons["story-paint-\(paint)"].tap()
            touchStory(500, 400) // the leaf of the door
            waitStory(for: "2/1", "the door was not coloured")
            pause(0.3)
            open(1, world)
            shot("\(paint == 6 ? 151 : 152)-story-door-world")
        }
        for p in 4...6 {
            app.buttons["story-next"].tap()
            waitStory(for: "\(p)/1", "page \(p) did not come")
        }
        shot("153-story-door-end")
        XCTAssertTrue(app.buttons["story-again"].exists, "no button to start again")
        app.buttons["back"].tap()
        waitCover("door", for: "1", "the cover does not have the child's colour")
        pause(0.8)
        shot("154-story-shelf-nine")
    }

    /// A book that reads itself aloud: the pages turn with the sound, it stops and starts, and the arrows turn a page.
    func testAudioBook() {
        app.terminate()
        app.launchArguments = ["-test.noWelcome", "YES", "-test.audioBook", "YES"]
        app.launch()
        let tab = app.buttons["tab-stories"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "no stories tab although there is a book")
        tab.tap()
        let book = app.buttons["audio-book-sample"]
        XCTAssertTrue(book.waitForExistence(timeout: 5), "the audio book is not on its tab")
        pause(0.8)
        shot("150-tab-stories")
        XCUIDevice.shared.orientation = .portrait
        sleep(2)
        shot("151-tab-stories-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        // The folder: its two books inside, not on the tab.
        XCTAssertFalse(app.buttons["audio-book-sample-a"].exists, "a book of the folder lies on the tab too")
        app.buttons["book-series-Próba kalandjai"].tap()
        XCTAssertTrue(app.buttons["audio-book-sample-a"].waitForExistence(timeout: 5), "the folder is empty")
        XCTAssertTrue(app.buttons["audio-book-sample-b"].exists, "the second book is not in the folder")
        XCTAssertFalse(app.buttons["audio-book-sample"].exists, "a book without a folder is in the folder")
        pause(0.8)
        shot("150b-book-folder")
        app.buttons["back"].tap()
        XCTAssertTrue(book.waitForExistence(timeout: 5), "Back does not lead out of the folder")
        pause(0.8)
        book.tap()
        let page = app.descendants(matching: .any)["audio-page"].firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 5), "the audio book did not open")
        func wait(for value: String, _ why: String) {
            let deadline = Date().addingTimeInterval(20)
            var seen: [String] = []
            while Date() < deadline {
                let now = page.value as? String ?? "nothing"
                if now != seen.last { seen.append(now) }
                if now == value { return }
                pause(0.2)
            }
            XCTFail("\(why): \(seen.joined(separator: ", ")) instead of \(value), events: \(page.label)")
        }
        wait(for: "2/3/play", "the page did not turn by itself")
        app.buttons["audio-play"].tap()
        wait(for: "2/3/pause", "the button did not stop the voice")
        shot("152-audio-book")
        app.buttons["audio-next"].tap()
        wait(for: "3/3/pause", "the arrow did not turn the page")
        page.tap()
        wait(for: "3/3/play", "a tap on the page did not start the voice")
        app.buttons["audio-prev"].tap()
        wait(for: "2/3/play", "the voice did not go back with the page")
        pause(2)
        wait(for: "2/3/play", "the voice did not go on after the jump")
        app.buttons["audio-next"].tap()
        pause(1)
        wait(for: "3/3/play", "the voice did not go on with the next page")
        app.buttons["back"].tap()
        XCTAssertTrue(book.waitForExistence(timeout: 5), "Back does not lead to the stories tab")
    }

    private var storyPage: XCUIElement { app.descendants(matching: .any)["story-page"].firstMatch }

    private func openStory(_ id: String) {
        let book = app.buttons["story-book-\(id)"]
        XCTAssertTrue(book.waitForExistence(timeout: 5), "no book \(id) on the shelf")
        book.tap()
        XCTAssertTrue(storyPage.waitForExistence(timeout: 5), "no story page")
    }

    /// Waits for the shelf and the number of parts on a book that have the child's own colour.
    private func waitCover(_ id: String, for value: String, _ why: String) {
        let book = app.buttons["story-book-\(id)"]
        XCTAssertTrue(book.waitForExistence(timeout: 5), "Back does not lead to the shelf")
        let deadline = Date().addingTimeInterval(5)
        while (book.value as? String) != value && Date() < deadline { pause(0.2) }
        XCTAssertEqual(book.value as? String, value, why)
    }

    /// Waits for "page number/number of coloured parts".
    private func waitStory(for value: String, _ why: String) {
        let page = storyPage
        let deadline = Date().addingTimeInterval(8)
        while (page.value as? String) != value && Date() < deadline { pause(0.2) }
        XCTAssertEqual(page.value as? String, value, why)
    }

    /// Taps a point of the 1024 x 768 page.
    private func touchStory(_ x: CGFloat, _ y: CGFloat) {
        let page = storyPage
        let f = page.frame
        let k = min(f.width / 1024, f.height / 768)
        page.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: (f.width - 1024 * k) / 2 + x * k, dy: (f.height - 768 * k) / 2 + y * k)).tap()
    }

    /// Number tracing after 20: pressing the green Next arrow loads 21 right away without leaving the screen.
    func testTraceNextAfter20() {
        app.terminate()
        app.launchArguments = ["-test.noWelcome", "YES", "-learn.bigNumbers", "YES"] // without it the list ends at 10
        app.launch()
        openMenu("learn-numbers")
        let twenty = app.buttons["learn-20"]
        scrollTo(twenty, in: app)
        XCTAssertTrue(twenty.waitForExistence(timeout: 10), "no 20 tile")
        twenty.tap()
        let board = app.descendants(matching: .any)["trace-board"]
        XCTAssertTrue(board.waitForExistence(timeout: 5), "no trace board for 20")
        trace(board, halfwayShot: "56b-trace-20-halfway")
        let next = app.buttons["trace-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 15), "trace-next did not appear after 20")
        next.tap()
        XCTAssertTrue(board.waitForExistence(timeout: 5), "trace board missing after tapping Next on 20")
        let nextValue = board.value as? String ?? ""
        XCTAssertFalse(nextValue.isEmpty, "21 stroke data missing after tapping Next on 20")
        shot("56c-trace-21-after-next")
        app.buttons["say-again"].tap()
        app.buttons["home"].firstMatch.tap()
        XCTAssertTrue(app.buttons["parent"].waitForExistence(timeout: 5), "home button did not return to Home")
    }

    /// Checks portrait layout across drawing, SoundPanel, sticker panel, PaperPicker, Pixel, and Letter Hunt.
    func testSoundAndPortrait() {
        XCUIDevice.shared.orientation = .portrait
        pause(0.8)
        let screen = app.windows.firstMatch.frame
        let _ = openSheet(mode: "mode-free")
        let back = app.buttons["back"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "no back button")
        XCTAssertGreaterThan(back.frame.midX, screen.midX, "portrait back button should stay on the right")

        app.buttons["drawing-voice"].tap()
        let music = app.buttons["sound-music"]
        XCTAssertTrue(music.waitForExistence(timeout: 5), "no sound panel")
        music.tap()
        app.buttons["sound-effects"].tap()
        XCTAssertTrue(app.sliders["music-volume"].exists, "no music volume slider in the sound panel")
        pause(0.3)
        shot("70c-sound-panel")
        music.tap()
        app.buttons["sound-effects"].tap()
        app.buttons["sound-close"].tap()

        app.buttons["tool-sticker"].tap()
        pause(0.4)
        shot("70d-portrait-stickers")
        app.buttons["sticker-0"].tap()

        goHome()
        openMenu("paper")
        let white = app.buttons["paper-white"]
        let yellow = app.buttons["paper-yellow"]
        XCTAssertTrue(white.waitForExistence(timeout: 5), "no paper picker")
        XCTAssertTrue(screen.contains(CGPoint(x: white.frame.minX + 2, y: white.frame.midY)), "paper-white clipped")
        XCTAssertTrue(screen.contains(CGPoint(x: yellow.frame.maxX - 2, y: yellow.frame.midY)), "paper-yellow clipped")
        shot("70e-portrait-paper")
        white.tap()
        XCTAssertTrue(app.descendants(matching: .any)["canvas"].waitForExistence(timeout: 10), "no paper canvas")

        goHome()
        openMenu("pixel")
        let p19 = app.buttons["pixel-19"]
        scrollTo(p19, in: app)
        XCTAssertTrue(p19.waitForExistence(timeout: 10), "no pixel-19")
        p19.tap()
        XCTAssertTrue(app.descendants(matching: .any)["pixel-grid"].waitForExistence(timeout: 5), "no pixel grid")
        let colour1 = app.buttons["pixel-colour-1"]
        if colour1.waitForExistence(timeout: 3) { colour1.tap() }
        pause(0.4)
        shot("70f-portrait-pixel")

        goHome()
        openMenu("letter-hunt")
        XCTAssertTrue(app.descendants(matching: .any)["hunt-target"].waitForExistence(timeout: 5), "no hunt target")
        pause(0.4)
        shot("70g-portrait-hunt")
    }

    /// Checks ParentGate backspace, wrong sum, close, and ScratchView header clearance.
    func testParentGateAndScratchNext() {
        let parent = app.buttons["parent"]
        XCTAssertTrue(parent.waitForExistence(timeout: 10), "no parent button")
        parent.tap()
        XCTAssertTrue(app.buttons["parent-close"].waitForExistence(timeout: 5), "no parent gate")
        app.buttons["key-1"].tap()
        app.buttons["key-⌫"].tap()
        app.buttons["key-0"].tap()
        app.buttons["key-OK"].tap()
        XCTAssertTrue(app.buttons["parent-close"].exists, "wrong sum should keep parent gate open")
        app.buttons["parent-close"].tap()

        goHome()
        openMenu("scratch")
        playOnePicture()
        let board = app.descendants(matching: .any)["scratch-board"]
        // The board shows once the picture's areas are worked out; that is slow on a busy cloud Mac.
        XCTAssertTrue(board.waitForExistence(timeout: 30),
                      "no scratch board (still on the menu: \(app.buttons["parent"].exists))")
        let back = app.buttons["back"].firstMatch
        XCTAssertFalse(back.frame.intersects(board.frame), "scratch back button overlaps board: \(back.frame) vs \(board.frame)")
        shot("70h-scratch-no-overlap")
    }

    // MARK: Every screen, lying and standing

    /// The screens of the drawing tab, each lying and standing.
    func testScreensDrawing() {
        openGallery()
        both("s01-gallery")
        goHome()
        both("s02-home-drawing")
        openMenu("paper")
        both("s03-paper")
        app.buttons["paper-black"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["canvas"].waitForExistence(timeout: 10), "no paper canvas")
        both("s04-paper-canvas")
        goHome()
        openMenu("mirror-menu")
        both("s05-mirror-menu")
        goHome()
        openMenu("mode-free")
        both("s06-mode-folders")
        app.buttons["folder-basic"].tap()
        both("s07-theme-folders")
        app.buttons["theme-hazi"].tap()
        both("s08-sheets")
        goHome()
        openMenu("scratch")
        playOnePicture()
        _ = app.descendants(matching: .any)["scratch-board"].waitForExistence(timeout: 40)
        both("s09-scratch")
    }

    /// The drawing screen with its panels, each lying and standing.
    func testScreensBoard() {
        let canvas = openSheet(mode: "mode-free")
        both("s10-free")
        canvas.pinch(withScale: 2, velocity: 2) // the zoom button makes the function column taller
        pause(0.5)
        both("s16-zoomed")
        tapWhenReady("zoom-reset")
        pause(0.5)
        openPanel("colour-button", expecting: "swatch-4")
        both("s11-colours")
        tapWhenReady("swatch-4")
        openPanel("tool-sticker", expecting: "sticker-0")
        both("s12-stickers")
        tapWhenReady("sticker-0")
        openPanel("drawing-voice", expecting: "sound-close")
        both("s13-sound")
        tapWhenReady("sound-close")
        openPanel("clear", expecting: "clear-no")
        both("s14-clear")
        tapWhenReady("clear-no")
        tapWhenReady("done")
        if app.buttons["word-letter-0"].waitForExistence(timeout: 5) { both("s15-word") }
    }

    private func tapWhenReady(_ id: String, timeout: TimeInterval = 5) {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: timeout), "missing button \(id)")
        button.tap()
    }

    private func openPanel(_ openerId: String, expecting expectedId: String, timeout: TimeInterval = 5) {
        tapWhenReady(openerId, timeout: timeout)
        let expected = app.buttons[expectedId]
        if !expected.waitForExistence(timeout: 3) {
            tapWhenReady(openerId, timeout: timeout)
            XCTAssertTrue(expected.waitForExistence(timeout: timeout), "panel from \(openerId) did not show \(expectedId)")
        }
    }

    /// The other ways to colour a sheet, each lying and standing.
    func testScreensModes() {
        for (i, mode) in ["tapFill", "assisted", "numbers", "trace"].enumerated() {
            let canvas = openSheet(mode: "mode-\(mode)")
            if mode == "numbers" { _ = waitForNumbers(canvas) }
            both("s2\(i)-\(mode)")
        }
    }

    /// The part game: its first part must be in view after a turn too.
    func testScreensParts() {
        let canvas = openSheet(mode: "mode-parts")
        for _ in 0..<40 where (canvas.value as? String ?? "").isEmpty { sleep(1) }
        sleep(1)
        both("s24-parts")
    }

    /// Pixel pictures, numbers and letters, each lying and standing.
    func testScreensLearning() {
        openMenu("pixel")
        both("s30-pixel-list")
        app.buttons["pixel-0"].tap()
        pause(0.5)
        both("s31-pixel-small")
        app.buttons["back"].firstMatch.tap()
        let big = app.buttons["pixel-22"]
        scrollTo(big, in: app)
        big.tap()
        pause(0.5)
        both("s32-pixel-big")
        goHome()
        openMenu("learn-numbers")
        both("s33-numbers")
        app.buttons["learn-8"].tap()
        pause(0.5)
        both("s34-trace-8")
        goHome()
        openMenu("learn-letters")
        both("s35-letters")
        app.buttons["learn-0"].tap()
        pause(0.5)
        both("s36-trace-a")
        goHome()
        openMenu("count-game")
        both("s37-count")
        goHome()
        openMenu("pairs-game")
        both("s38-pairs")
    }

    /// The games, each lying and standing.
    func testScreensGames() {
        app.buttons["tab-games"].tap()
        both("s40-home-games")
        for (i, id) in ["letter-hunt", "maze-game", "colour-mix", "next-game", "balloon-game", "story", "sticker-scene", "aquarium", "scribble-pet", "railway", "dress-up", "sound-quiz"].enumerated() {
            openMenu(id)
            pause(1)
            both("s4\(i + 1)-\(id)")
            goHome()
        }
    }

    /// Puzzle and memory with the most pieces, then the parents' screens, each lying and standing.
    func testScreensPuzzle() {
        openMenu("memory-game")
        pickLevel("memory-level-3")
        _ = app.descendants(matching: .any)["memory-card-19"].waitForExistence(timeout: 40)
        both("s50-memory-20")
        pickLevel("memory-level-0")
        goHome()
        openMenu("puzzle-game")
        both("s51-puzzle-pick")
        app.buttons["puzzle-surprise"].tap()
        pickLevel("puzzle-level-4")
        _ = app.descendants(matching: .any)["puzzle-piece-23"].waitForExistence(timeout: 40)
        both("s52-puzzle-24")
        pickLevel("puzzle-level-0")
        goHome()
        app.buttons["parent"].tap()
        both("s53-parent-sum")
        let sum = app.staticTexts["parent-sum"]
        let numbers = sum.label.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard numbers.count >= 2 else { return XCTFail("unreadable sum: \(sum.label)") }
        for digit in String(numbers[0] + numbers[1]) { app.buttons["key-\(digit)"].tap() }
        app.buttons["key-OK"].tap()
        pause(0.5)
        both("s54-parent-settings")
    }

    /// Two pictures of the screen, lying and standing, with a check of the buttons on each.
    private func both(_ name: String) {
        pause(0.4)
        shot("\(name)-L")
        checkButtons("\(name)-L")
        XCUIDevice.shared.orientation = .portrait
        waitForOrientation(portrait: true)
        shot("\(name)-P")
        checkButtons("\(name)-P")
        XCUIDevice.shared.orientation = .landscapeLeft
        waitForOrientation(portrait: false)
    }

    private func waitForOrientation(portrait: Bool, timeout: TimeInterval = 3) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let f = app.windows.firstMatch.frame
            if portrait ? (f.height > f.width) : (f.width > f.height) {
                break
            }
            pause(0.2)
        }
        pause(0.5)
    }

    /// No button may be cut off at the side of the screen, and outside a list none may be cut off at the top or bottom.
    /// Buttons that lie over each other are only noted (a panel covers the buttons under it on purpose).
    private func checkButtons(_ name: String) {
        guard let root = try? app.snapshot() else { return }
        let screen = app.windows.firstMatch.frame
        var buttons: [(id: String, frame: CGRect)] = []
        func walk(_ e: XCUIElementSnapshot, inList: Bool) {
            if e.elementType == .button, !e.identifier.isEmpty, e.frame.width > 0 {
                let f = e.frame
                let cutAtSide = f.minX < -1 || f.maxX > screen.width + 1
                let cutAtEnd = !inList && (f.minY < -1 || f.maxY > screen.height + 1)
                // The balloons fly in and out of the screen on purpose.
                if cutAtSide || cutAtEnd, Int(e.identifier.dropFirst("balloon-".count)) == nil || !e.identifier.hasPrefix("balloon-") { XCTFail("\(name): \(e.identifier) is cut off: \(f) on \(screen.size)") }
                if !inList { buttons.append((e.identifier, f)) }
            }
            for child in e.children { walk(child, inList: inList || e.elementType == .scrollView || e.elementType == .collectionView) }
        }
        walk(root, inList: false)
        var notes: [String] = []
        for i in buttons.indices {
            for j in buttons.indices where j > i {
                let common = buttons[i].frame.intersection(buttons[j].frame)
                if common.width > 4, common.height > 4 { notes.append("\(buttons[i].id) + \(buttons[j].id)") }
            }
        }
        if !notes.isEmpty { print("OVERLAP \(name): \(notes.joined(separator: ", "))") }
    }

    /// Presses back until the home screen shows (its drawing folder card is there).
    private func goHome() {
        var tries = 0
        while !app.buttons["parent"].exists && tries < 6 {
            let back = app.buttons["back"].firstMatch
            if !back.waitForExistence(timeout: 3) { break }
            back.tap()
            pause(0.5)
            tries += 1
        }
        if app.buttons["tab-drawing"].exists { app.buttons["tab-drawing"].tap() } // the menu stays on the last tab
    }

    /// Home, then the tab with the finished drawings.
    private func openGallery() {
        goHome()
        app.buttons["tab-gallery"].tap()
    }

    /// Kaparós kép remembers the way to play; a test that failed may have left the hidden things on.
    private func playOnePicture() {
        let picture = app.buttons["scratch-mode-picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 10), "no button for the one picture")
        picture.tap()
    }

    /// Taps a first-level home folder (drawing or tasks).
    private func openMenu(_ id: String) {
        let menu = app.buttons[id]
        scrollTo(menu, in: app) // the home grid is lazy: cards below the fold do not exist yet
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "no \(id) folder")
        menu.tap()
        pause(0.5)
    }

    /// Follows the trace board's current stroke, piece by piece, until no stroke is left.
    private func trace(_ board: XCUIElement, halfwayShot: String) {
        for stroke in 0..<8 {
            guard board.exists else { break } // all traced: the reward replaces the board
            let value = board.value as? String ?? ""
            let points = value.split(separator: ";").compactMap { pair -> CGVector? in
                let c = pair.split(separator: ",")
                guard c.count == 2, let x = Double(c[0]), let y = Double(c[1]) else { return nil }
                return CGVector(dx: x, dy: y)
            }
            guard points.count >= 2 else { break }
            // Absolute screen points, so a stroke that ends early cannot fail on the vanished board.
            let f = board.frame
            func at(_ p: CGVector) -> XCUICoordinate {
                app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: f.minX + p.dx * f.width, dy: f.minY + p.dy * f.height))
            }
            var i = 0
            while i + 1 < points.count {
                let j = min(i + 2, points.count - 1)
                at(points[i]).press(forDuration: 0.02, thenDragTo: at(points[j]))
                i = j
            }
            if stroke == 0 { shot(halfwayShot) }
            pause(0.5) // the last stroke swaps the board for the reward; let that finish before looking again
        }
    }

    /// Centre of a square in the 10 x 10 pixel grid, as a share of the grid view.
    private func cell(_ col: Int, _ row: Int) -> CGVector {
        CGVector(dx: 0.065 + CGFloat(col) * 0.0967, dy: 0.065 + CGFloat(row) * 0.0967)
    }

    private func openSheet(mode: String) -> XCUIElement {
        goHome() // a second sheet starts from wherever the last one ended
        openMenu(mode)
        let theme = app.buttons["folder-basic"]
        XCTAssertTrue(theme.waitForExistence(timeout: 10), "no folder card")
        theme.tap()
        let hazi = app.buttons["theme-hazi"]
        XCTAssertTrue(hazi.waitForExistence(timeout: 10), "no Háziállatok folder")
        hazi.tap()
        // The part game finds its simple sheets one by one, and the first one need not be sheet 0.
        let sheet = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sheet-'")).firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 100), "no sheet")
        sheet.tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas")
        sleep(4) // the area map is built in the background
        return canvas
    }

    /// The number badges appear when the area map is ready (slow in a debug build): wait up to 30 s.
    private func waitForNumbers(_ canvas: XCUIElement) -> String {
        for _ in 0..<30 {
            if let v = canvas.value as? String, !v.isEmpty { return v }
            sleep(1)
        }
        return canvas.value as? String ?? ""
    }

    private func pickColour(_ i: Int) {
        app.buttons["colour-button"].tap()
        app.buttons["swatch-\(i)"].tap()
    }

    private func tap(_ canvas: XCUIElement, _ at: (CGFloat, CGFloat)) {
        canvas.coordinate(withNormalizedOffset: CGVector(dx: at.0, dy: at.1)).tap()
    }

    /// Vector PDF line art: free draw, fill mode, and pinch zoom in/out must render tiles without crashing.
    func testVectorZoomAndFill() {
        let free = app.buttons["mode-free"]
        scrollTo(free, in: app)
        XCTAssertTrue(free.waitForExistence(timeout: 10), "no free mode card")
        free.tap()
        app.buttons["folder-basic"].tap()
        app.buttons["theme-hazi"].tap()
        let first = app.buttons["sheet-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 10), "no hazi sheet-0")
        first.tap()
        let canvas = app.descendants(matching: .any)["canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas in free mode")
        draw(canvas, tool: "tool-crayon", from: (0.35, 0.45), to: (0.65, 0.55))
        canvas.pinch(withScale: 2.5, velocity: 1.5)
        pause(0.8)
        canvas.pinch(withScale: 0.4, velocity: -1.5)
        pause(0.5)
        app.buttons["home"].tap()

        let fill = app.buttons["mode-tapFill"]
        scrollTo(fill, in: app)
        XCTAssertTrue(fill.waitForExistence(timeout: 10), "no fill mode card")
        fill.tap()
        app.buttons["folder-basic"].tap()
        app.buttons["theme-hazi"].tap()
        XCTAssertTrue(first.waitForExistence(timeout: 10), "no hazi sheet-0 in fill mode")
        first.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "no canvas in fill mode")
        pause(2.5)
        tap(canvas, (0.5, 0.5))
        canvas.pinch(withScale: 2.5, velocity: 1.5)
        pause(0.8)
        shot("90-vector-zoom-fill")
        canvas.pinch(withScale: 0.4, velocity: -1.5)
        pause(0.5)
    }

    private func draw(_ canvas: XCUIElement, tool: String, from a: (CGFloat, CGFloat), to b: (CGFloat, CGFloat)) {
        let button = app.buttons[tool]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "no \(tool) button")
        button.tap()
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: a.0, dy: a.1))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: b.0, dy: b.1))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    /// Short settle time before a screenshot (the old one-second waits were longer than the animations).
    /// Opens the level panel ("maze-level-3" is a card behind the button "maze-level-open") and takes a card.
    private func pickLevel(_ id: String, shot name: String? = nil) {
        let open = app.buttons[String(id.prefix(while: { !$0.isNumber })) + "open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 10), "no level button for \(id)")
        open.tap()
        let card = app.buttons[id].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "no level card \(id)")
        pause(0.3)
        if let name { shot(name) }
        card.tap()
        pause(0.4)
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    /// The mean red, green and blue of the whole screen, 0 to 255.
    private func meanColour() -> [Double] {
        let side = 32
        guard let image = XCUIScreen.main.screenshot().image.cgImage,
              let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return [0, 0, 0] }
        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let bytes = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return [0, 0, 0] }
        var sums: [Double] = [0, 0, 0]
        for i in 0..<(side * side) {
            for c in 0..<3 { sums[c] += Double(bytes[i * 4 + c]) }
        }
        return sums.map { $0 / Double(side * side) }
    }

    private func shot(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] {
            try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        }
    }

    /// Hangfelismerő: plays a sound, checks a wrong tap and the right tap, and verifies layout in landscape and portrait.
    func testSoundQuiz() {
        openMenu("sound-quiz")
        let play = app.buttons["sound-quiz-play"]
        XCTAssertTrue(play.waitForExistence(timeout: 5), "no play button")
        play.tap()
        let first = app.buttons["sound-quiz-choice-0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5), "no choices")
        both("s-sound-quiz")
        var wrongIndex: Int?
        var targetIndex: Int?
        for i in 0..<4 {
            let b = app.buttons["sound-quiz-choice-\(i)"]
            guard b.exists else { continue }
            if (b.value as? String) == "target" {
                targetIndex = i
            } else if wrongIndex == nil {
                wrongIndex = i
            }
        }
        if let wrongIndex {
            app.buttons["sound-quiz-choice-\(wrongIndex)"].tap()
            pause(0.4)
        }
        XCTAssertNotNil(targetIndex, "no target choice found")
        if let targetIndex {
            app.buttons["sound-quiz-choice-\(targetIndex)"].tap()
            pause(1.3)
        }
    }

    /// Lazy grids build cards only near the screen: swipe up until the element exists and can be tapped.
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        if scrollCurrentList(to: element, in: app) { return }
        // On the home screen the card may be on the other tab. (Under the parents' screen the tabs exist but cannot be tapped.)
        for tab in ["tab-games", "tab-drawing"] {
            let tabButton = app.buttons[tab]
            guard tabButton.exists && tabButton.isHittable else { continue }
            tabButton.tap()
            pause(0.4)
            if scrollCurrentList(to: element, in: app) { return }
        }
    }

    private func scrollCurrentList(to element: XCUIElement, in app: XCUIApplication) -> Bool {
        if element.exists && element.isHittable { return true }
        var tries = 0
        while !(element.exists && element.isHittable) && tries < 6 {
            app.swipeUp()
            tries += 1
        }
        if element.exists && element.isHittable { return true }
        tries = 0
        while !(element.exists && element.isHittable) && tries < 12 {
            app.swipeDown() // the list may have been scrolled past it
            tries += 1
        }
        return element.exists && element.isHittable
    }
}
