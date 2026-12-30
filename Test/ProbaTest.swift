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

    // MARK: steps

    func safariTab(_ path: String, answer: [String]) {
        open(path)
        ask("safari-\(path)", answer: answer)
    }

    func icon(_ path: String, _ name: String, answer: [String], taps: Int) {
        open(path)
        guard tap(["Page Menu", "PageFormatMenuButton", "More", "MoreMenuButton", "Share", "ShareButton"], in: [safari], "menu") else { return }
        if !exists("Add to Home Screen", in: [safari, sb], 3) { tap(["Share", "ShareButton"], in: [safari], "share") }
        if !exists("Add to Home Screen", in: [safari, sb], 4) { tap(["View More", "More"], in: [safari, sb], "view-more") }
        for _ in 0..<4 where !exists("Add to Home Screen", in: [safari, sb], 2) { safari.swipeUp() }
        guard tap(["Add to Home Screen"], in: [safari, sb], "add-to-home") else { return }
        sleep(2); shot("\(name)-add-sheet")
        guard tap(["Add"], in: [safari, sb, webapp], "add") else { return }
        sleep(3)
        openIcon(name)
        for n in 1...taps { ask("\(name)-icon-tap\(n)", answer: answer) }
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
        if !i.exists { dump("no-icon-\(name)", sb); XCTFail("no icon \(name)"); return }
        i.tap(); sleep(5); shot("\(name)-open")
    }

    func open(_ path: String) {
        XCUIDevice.shared.system.open(URL(string: "http://localhost:8123/\(path)/")!)
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 40)); sleep(5)
        tap(["Continue", "Not Now", "Close"], in: [safari], nil, 1)
    }

    /// Taps the middle of the screen (the page is one big button) and answers every question that follows.
    func ask(_ name: String, answer: [String]) {
        sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).tap()
        for n in 1...3 {
            sleep(2); shot("\(name)-\(n)")
            let from = [sb, safari, webapp, view]
            for a in from { for e in a.alerts.allElementsBoundByIndex { print("PROBA \(name): question \"\(e.label)\" buttons \(e.buttons.allElementsBoundByIndex.map(\.label))") } }
            if !tap(answer, in: from, nil, 2) { break }
            print("PROBA \(name): answered \(answer[0])")
        }
        sleep(3); shot("\(name)-end")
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
