import UIKit
import XCTest

/// Adds a test page to the Home Screen through Safari, opens the icon and asks for the location.
/// The page writes every answer to the server's log; this side only taps, answers the prompts and takes pictures.
final class ProbaTest: XCTestCase {
    let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    let webapp = XCUIApplication(bundleIdentifier: "com.apple.webapp")
    let view = XCUIApplication(bundleIdentifier: "com.apple.SafariViewService")
    let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    let yes = ["Allow While Using App", "Allow", "Allow Once"]
    let no = ["Don’t Allow", "Don't Allow"]

    override func setUp() { continueAfterFailure = true }

    // Each of these runs on a simulator that was just erased.
    func test1SafariThenIconsAllowed() {
        safariTab("a", answer: yes)
        icon("a", "ProbaA", answer: yes, taps: 1)
        icon("b", "ProbaB", answer: yes, taps: 1)
        reopen("ProbaA")
        reopen("ProbaB")
        locationSettings()
    }
    func test2FreshIconAllowed() { icon("b", "ProbaB", answer: yes, taps: 1); locationSettings() }
    func test3IconRefusedThenRetried() {
        icon("b", "ProbaB", answer: no, taps: 3)
        reopen("ProbaB")
        locationSettings()
        safariTab("b", answer: yes)
        reopen("ProbaB")
    }
    func test4SafariRefusedThenIcon() { safariTab("b", answer: no); icon("b", "ProbaB", answer: yes, taps: 3); locationSettings() }

    // Ways out of the icon, each followed by the question for the location (WebKit bug 332895: a closed sheet refuses everything until the app is swiped away).
    func test5SheetThenAsk() { icon("b", "ProbaB", answer: yes, taps: 0); sheet(); ask("after-sheet", answer: yes); again(); ask("after-sheet-reload", answer: yes); quit("ProbaB"); ask("after-quit", answer: yes) }
    func test6AllowedThenSheet() { icon("b", "ProbaB", answer: yes, taps: 1); sheet(); ask("after-sheet", answer: yes); again(); ask("after-sheet-reload", answer: yes); quit("ProbaB"); ask("after-quit", answer: yes) }
    func test7NavThenAsk() { icon("b", "ProbaB", answer: yes, taps: 0); row(0.609); sleep(12); shot("nav"); closeSheet(); ask("after-nav", answer: yes); quit("ProbaB"); ask("after-quit", answer: yes) }
    func test8SafariThenAsk() { icon("b", "ProbaB", answer: yes, taps: 0); outside(0.683, "safari"); ask("after-safari", answer: yes); quit("ProbaB"); ask("after-quit", answer: yes) }
    func test9MapsThenAsk() { icon("b", "ProbaB", answer: yes, taps: 0); outside(0.758, "maps"); ask("after-maps", answer: yes); quit("ProbaB"); ask("after-quit", answer: yes) }
    func testASettingAllowThenSheet() {
        safariTab("b", answer: yes); everywhere("Allow")
        icon("b", "ProbaB", answer: yes, taps: 1); sheet(); ask("after-sheet", answer: yes); again(); ask("after-sheet-reload", answer: yes); quit("ProbaB"); ask("after-quit", answer: yes)
    }
    func testBInsideTheSheet() { icon("b", "ProbaB", answer: no, taps: 1); row(0.535); sleep(12); shot("sheet"); ask("inside-sheet", answer: yes); closeSheet(); ask("after-sheet", answer: yes) }

    // The same as test 6 with other ways out, and without any: which of them makes the next page be refused? Two reloads, because one could be luck.
    func testCAllowedThenReload() { icon("b", "ProbaB", answer: yes, taps: 1); reloads() }
    func testDAllowedSafariReload() { icon("b", "ProbaB", answer: yes, taps: 1); outside(0.683, "safari"); reloads() }
    func testEAllowedMapsReload() { icon("b", "ProbaB", answer: yes, taps: 1); outside(0.758, "maps"); reloads() }
    func testFAllowedNavReload() { icon("b", "ProbaB", answer: yes, taps: 1); row(0.609); sleep(12); shot("nav"); closeSheet(); reloads() }
    func testGRefusedThenReload() { icon("b", "ProbaB", answer: no, taps: 1); reloads() }
    /// Nothing was asked or allowed before the sheet: the first question comes from the page that is loaded after it.
    func testHSheetReloadThenFirstAsk() { icon("b", "ProbaB", answer: yes, taps: 0); sheet(); reloads() }
    func reloads() { again(); ask("reload-1", answer: yes); again(); ask("reload-2", answer: yes); quit("ProbaB"); ask("after-quit", answer: yes); again(); ask("after-quit-reload", answer: yes) }

    // Safari gets the location and the icon does not, also after it was swiped away and added again: which switch does that?
    /// Every program that Location Services lists after both were allowed is set to Never, one at a time.
    func testLNeverInSettings() {
        icon("b", "ProbaB", answer: yes, taps: 1); safariTab("a", answer: yes)
        locationSettings()
        let known = ["App Clips", "Share My Location", "Siri", "System Services", "Location Services", "Location Alerts", ""]
        let names = settings.cells.allElementsBoundByIndex.map { $0.label.components(separatedBy: ",")[0] }.filter { !known.contains($0) }
        print("PROBA location-services lists \(names)")
        for n in names {
            for choice in ["Never", "Ask Next Time", "While Using the App"] {
                choose(n, choice); fresh(); ask("icon-\(choice)", answer: yes); again(); ask("icon-\(choice)-reload", answer: yes); locationSettings()
            }
            choose(n, "Never"); safariTab("a", answer: yes)
        }
    }
    /// The app switcher shows the last used app in the middle, so the icon has to be open before it is swiped away.
    func fresh() { openIcon("ProbaB"); quit("ProbaB") }
    func choose(_ name: String, _ choice: String) {
        let row = settings.cells.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        guard row.exists else { print("PROBA no entry \(name)"); dump("no-entry", settings); return }
        row.tap()
        sleep(2); shot("entry-\(name.prefix(15))"); dump("entry", settings)
        let e = settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", choice)).firstMatch
        if e.exists { e.tap(); sleep(1) } else { print("PROBA no choice \(choice) for \(name)") }
        shot("entry-\(name.prefix(15))-\(choice.prefix(5))")
    }
    /// The same from outside: the permission is taken from one program at a time.
    func testKTakenAway() {
        icon("b", "ProbaB", answer: yes, taps: 1)
        for who in ["com.apple.webapp", "com.apple.SafariViewService", "com.apple.mobilesafari"] {
            mac("revoke", who); fresh(); ask("icon-without-\(who)", answer: yes); again(); ask("icon-without-\(who)-reload", answer: yes); mac("reset", who)
        }
        locationSettings()
    }
    /// Safari's own setting for all websites: Deny, then Ask, then Allow. Does the icon follow, and does it need to be closed first?
    func testMSafariSetting() {
        icon("b", "ProbaB", answer: yes, taps: 0)
        for choice in ["Deny", "Ask", "Allow"] {
            everywhere(choice); openIcon("ProbaB"); ask("icon-\(choice)-still-open", answer: yes)
            quit("ProbaB"); ask("icon-\(choice)-closed", answer: yes); safariTab("a", answer: yes)
        }
    }

    /// Screen Time can lock Location Services: who has the permission keeps it, a new program gets nothing. Is that the icon's refusal without a question?
    func testNScreenTimeLock() {
        safariTab("a", answer: yes); icon("b", "ProbaB", answer: yes, taps: 0)
        screenTime("Don"); fresh(); ask("icon-locked", answer: yes); again(); ask("icon-locked-reload", answer: yes)
        safariTab("a", answer: yes)
        screenTime("Allow"); fresh(); ask("icon-unlocked", answer: yes)
    }
    /// The same when the icon already had the location before the lock.
    func testOAllowedThenLock() {
        safariTab("a", answer: yes); icon("b", "ProbaB", answer: yes, taps: 1)
        screenTime("Don"); fresh(); ask("icon-locked", answer: yes); safariTab("a", answer: yes)
    }
    /// Settings, Screen Time, Content & Privacy Restrictions and, in iOS 27, one of its two last sections: "Allow Changes" or "Don’t Allow Changes" for Location Services.
    func screenTime(_ choice: String) {
        settings.terminate(); settings.launch(); sleep(2)
        guard go("Screen Time"), go("Content & Privacy Restrictions") else { XCTFail("no Screen Time"); return }
        let w = settings.switches.firstMatch
        if w.exists, (w.value as? String) == "0" { w.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap(); sleep(2); shot("st-on"); say("switched on") }
        if !go("Location Services", 4) {
            var found = false
            for section in ["Allow Changes to Settings", "Privacy Restrictions"] where !found {
                if go(section) { found = go("Location Services", 4); if !found { settings.navigationBars.buttons.firstMatch.tap(); sleep(2) } }
            }
            guard found else { XCTFail("no Location Services"); return }
        }
        let c = settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS 'Allow'", choice)).allElementsBoundByIndex.last { $0.isHittable }
        if let c { c.tap(); sleep(2) } else { XCTFail("no choice \(choice)") }
        shot("st-\(choice)"); dump("st-\(choice)", settings); say("chosen \(choice)")
    }
    @discardableResult func go(_ step: String, _ swipes: Int = 8) -> Bool {
        let e = settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ AND elementType != %d", step, XCUIElement.ElementType.navigationBar.rawValue)).firstMatch
        for _ in 0..<swipes where !(e.exists && e.isHittable) { settings.swipeUp() }
        guard e.exists && e.isHittable else { say("no \(step)"); shot("no-\(step)"); dump("no-\(step)", settings); return false }
        e.tap(); sleep(3); shot("st-\(step)"); dump("st-\(step)", settings); say("after \(step)"); return true
    }
    func say(_ what: String) {
        let l = settings.descendants(matching: .any).matching(NSPredicate(format: "label != ''")).allElementsBoundByIndex.prefix(140).map(\.label)
        print("PROBA settings \(what): \(NSOrderedSet(array: l).array.map { "\($0)".prefix(60) }.joined(separator: " | "))")
    }

    // MARK: steps

    /// The Mac under the iPhone does what the iPhone cannot do to itself.
    func mac(_ what: String, _ who: String) {
        let done = DispatchSemaphore(value: 0); var said = "no answer"
        URLSession.shared.dataTask(with: URL(string: "http://localhost:8123/mac/\(what)/\(who)")!) { d, _, e in said = d.flatMap { String(data: $0, encoding: .utf8) } ?? "\(String(describing: e))"; done.signal() }.resume()
        _ = done.wait(timeout: .now() + 60); print("PROBA \(what) \(who): \(said)"); sleep(2)
    }

    func row(_ y: Double) { sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)).tap() }
    func again() { row(0.833); sleep(6); loaded("again") }
    /// The page inside has to be there before the sheet is closed: an empty sheet says nothing.
    func sheet() { row(0.535); sleep(8); loaded("sheet"); shot("sheet"); for a in [webapp, view, sb] where a == sb || a.state == .runningForeground { dump("sheet", a) }; closeSheet() }
    func closeSheet() {
        if !tap(["Done", "Close"], in: [webapp, view, sb], nil, 5) { shot("no-done"); for a in [webapp, view] { dump("no-done", a) }; row(0.09) }
        sleep(2); shot("sheet-closed")
    }
    func outside(_ y: Double, _ name: String) {
        row(y); sleep(6); shot("\(name)-1")
        tap(["Open"], in: [sb, webapp, view], nil, 3); sleep(6); shot("\(name)-2")
        openIcon("ProbaB")
    }
    /// What a person does: swipes the app away in the app switcher.
    func quit(_ name: String) {
        XCUIDevice.shared.press(.home); sleep(1)
        let from = sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.995))
        from.press(forDuration: 0.1, thenDragTo: sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)), withVelocity: .slow, thenHoldForDuration: 1)
        sleep(2); shot("switcher"); dump("switcher", sb)
        sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05, thenDragTo: sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02)), withVelocity: .fast, thenHoldForDuration: 0)
        sleep(2); shot("swiped-away")
        openIcon(name)
    }
    /// Settings, Apps, Safari, Location, Other Websites.
    func everywhere(_ choice: String) {
        settings.terminate(); settings.launch(); sleep(2)
        for step in ["Apps", "Safari", "Location"] {
            let e = settings.descendants(matching: .any).matching(NSPredicate(format: "label == %@", step)).firstMatch
            for _ in 0..<8 where !(e.exists && e.isHittable) { settings.swipeUp() }
            if e.exists { e.tap(); sleep(2) } else { dump("no-\(step)", settings); shot("no-\(step)"); XCTFail("no \(step)"); return }
        }
        shot("safari-location"); dump("safari-location", settings)
        let all = settings.descendants(matching: .any).matching(NSPredicate(format: "label == %@", choice)).allElementsBoundByIndex
        all.last?.tap(); sleep(1); shot("safari-location-\(choice)")
    }

    func safariTab(_ path: String, answer: [String]) {
        open(path)
        ask("safari-\(path)", answer: answer)
    }

    func icon(_ path: String, _ name: String, answer: [String], taps: Int) {
        for n in 1...3 where !hasIcon(name) { addIcon(path, name, last: n == 3) }
        openIcon(name)
        if taps > 0 { for n in 1...taps { ask("\(name)-icon-tap\(n)", answer: answer) } }
    }

    func hasIcon(_ name: String) -> Bool {
        XCUIDevice.shared.press(.home); sleep(2)
        return sb.icons[name].firstMatch.exists
    }

    /// Safari's page menu, Share, View More, Add to Home Screen, Add.
    func addIcon(_ path: String, _ name: String, last: Bool) {
        safari.terminate(); open(path)
        let step = { (s: String) -> String? in last ? s : nil }, add = "Add to Home Screen"
        guard tap(["Page Menu", "MoreMenuButton", "PageFormatMenuButton"], in: [safari], step("menu")) else { return }
        guard tap(["Share", "ShareButton"], in: [safari], step("share")) else { return }
        sleep(3)
        if !exists(add, in: [safari, sb], 2) { tap(["View More"], in: [safari, sb], nil, 6); sleep(1) } // "More" is not tapped: it also ends the row of apps
        for _ in 0..<4 where !exists(add, in: [safari, sb], 2) { safari.swipeUp() }
        guard tap([add], in: [safari, sb], step("add-to-home")) else { shot("\(name)-no-add"); return }
        // the button waits until the sheet has read the page's icon and manifest
        let b = [safari, sb].map { $0.buttons["Add"].firstMatch }, end = Date().addingTimeInterval(40)
        while Date() < end { if let e = b.first(where: { $0.exists && $0.isEnabled }) { shot("\(name)-add-sheet"); e.tap(); sleep(4); return }; usleep(400_000) }
        shot("\(name)-add-never-enabled"); if last { dump("add-never-enabled", safari) }
    }

    func reopen(_ name: String) {
        webapp.terminate(); view.terminate()
        openIcon(name)
        ask("\(name)-reopened", answer: yes)
    }

    func openIcon(_ name: String) {
        XCUIDevice.shared.press(.home); sleep(2)
        let i = sb.icons[name].firstMatch
        for _ in 0..<3 where !(i.exists && i.isHittable) { sb.swipeLeft(); sleep(1) }
        if !i.exists { dump("no-icon-\(name)", sb); shot("no-icon"); continueAfterFailure = false; XCTFail("no icon \(name)"); return }
        i.tap(); sleep(3); loaded(name); shot("\(name)-open")
    }

    func open(_ path: String) {
        XCUIDevice.shared.system.open(URL(string: "http://localhost:8123/\(path)/")!)
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 40))
        // the first page of a clean Safari is slow; "Close" is not tapped here because that is also the name of the button that stops loading
        for n in 1...3 {
            if safari.buttons["again"].waitForExistence(timeout: 30) { sleep(1); return }
            shot("not-loaded-\(n)")
            tap(["Continue", "Not Now"], in: [safari], nil, 1)
            XCUIDevice.shared.system.open(URL(string: "http://localhost:8123/\(path)/")!)
        }
        dump("not-loaded", safari); XCTFail("page \(path) not loaded")
    }

    /// Taps the middle of the screen (the page is one big button) and answers every question that follows.
    func ask(_ name: String, answer: [String]) {
        sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        // the question can take several seconds here; after an answer a second one may follow
        var end = Date().addingTimeInterval(12), n = 0
        while Date() < end {
            let from = [sb, safari, webapp, view].filter { $0 == sb || $0.state == .runningForeground }
            if let q = from.lazy.flatMap({ $0.alerts.allElementsBoundByIndex }).first {
                n += 1; shot("\(name)-question-\(n)")
                print("PROBA \(name): question \"\(q.label)\" buttons \(q.buttons.allElementsBoundByIndex.map(\.label))")
                if tap(answer, in: from, nil, 3) { print("PROBA \(name): answered \(answer[0])"); end = Date().addingTimeInterval(7) } else { break }
            }
            usleep(500_000)
        }
        if n == 0 { print("PROBA \(name): no question") }
        shot("\(name)-end")
    }

    /// The first start of a web app takes up to a minute here. The page has come when its own dark blue is on the screen.
    func loaded(_ name: String) {
        let end = Date().addingTimeInterval(240), start = Date()
        repeat {
            if let c = XCUIScreen.main.screenshot().image.cgImage, let px = c.cropping(to: CGRect(x: c.width / 12, y: c.height * 45 / 100, width: 1, height: 1)) {
                var p = [UInt8](repeating: 0, count: 4)
                CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(px, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                if p[0] < 40 && p[2] > 35 && p[2] < 75 && p[2] > p[0] + 15 { print("PROBA \(name): page there after \(Int(Date().timeIntervalSince(start))) s"); sleep(2); return }
            }
            sleep(1)
        } while Date() < end
        shot("\(name)-never-loaded"); XCTFail("\(name): the page did not come")
    }

    /// Where iOS keeps the answers: the list in Settings, Privacy & Security, Location Services.
    func locationSettings() {
        settings.terminate(); settings.launch(); sleep(2)
        for step in ["Privacy & Security", "Location Services"] {
            let e = settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", step)).firstMatch
            for _ in 0..<6 where !(e.exists && e.isHittable) { settings.swipeUp() }
            if e.exists { e.tap(); sleep(2) } else { dump("no-\(step)", settings) }
        }
        shot("location-services"); dump("location-services", settings)
    }

    // MARK: tools

    func find(_ label: String, in apps: [XCUIApplication]) -> XCUIElement? {
        for a in apps where a.state == .runningForeground || a == sb {
            for q in [a.buttons, a.cells, a.staticTexts, a.otherElements] {
                let e = q[label].firstMatch
                if e.exists && e.isHittable { return e }
            }
        }
        return nil
    }

    func exists(_ label: String, in apps: [XCUIApplication], _ wait: TimeInterval) -> Bool {
        let end = Date().addingTimeInterval(wait)
        repeat { if find(label, in: apps) != nil { return true }; usleep(300_000) } while Date() < end
        return false
    }

    /// With a step name a missing button is a failure and the whole screen is written down; without one it is only a try.
    @discardableResult func tap(_ labels: [String], in apps: [XCUIApplication], _ step: String?, _ wait: TimeInterval = 8) -> Bool {
        let end = Date().addingTimeInterval(wait)
        repeat {
            for l in labels { if let e = find(l, in: apps) { e.tap(); return true } }
            usleep(300_000)
        } while Date() < end
        if let step { shot("missing-\(step)"); apps.forEach { dump("missing-\(step)", $0) }; XCTFail("missing: \(step)") }
        return false
    }

    func shot(_ name: String) { keep(XCTAttachment(screenshot: XCUIScreen.main.screenshot()), name) }
    func dump(_ name: String, _ app: XCUIApplication) { keep(XCTAttachment(string: app.debugDescription), name + "-tree") }
    func keep(_ a: XCTAttachment, _ name: String) { a.name = name; a.lifetime = .keepAlways; add(a) }
}
