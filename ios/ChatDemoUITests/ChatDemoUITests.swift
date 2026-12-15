import XCTest

final class ChatDemoUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--uitest-seed"]
        app.launch()
    }

    private func attachScreenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// 验证原生顶栏与 Web 状态双向联动：自动朗读切换、菜单打开/关闭、新对话、设置弹层隐藏原生顶栏。
    func testNativeTopBarControlsAndBridge() throws {
        let menu = app.buttons["打开边栏"]
        XCTAssertTrue(menu.waitForExistence(timeout: 20), "原生菜单按钮应出现")
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 20), "WebView 应加载完成")
        attachScreenshot("01-native-topbar-welcome")

        // 自动朗读：原生按钮点击 → React 状态 → nativeState 回传 → 图标/可访问性标签切换
        let autoReadOn = app.buttons["开启自动朗读"]
        XCTAssertTrue(autoReadOn.waitForExistence(timeout: 5))
        autoReadOn.tap()
        let autoReadOff = app.buttons["关闭自动朗读"]
        XCTAssertTrue(autoReadOff.waitForExistence(timeout: 3), "自动朗读开启后按钮应变为关闭自动朗读")
        attachScreenshot("02-native-topbar-autoread-on")
        autoReadOff.tap()
        XCTAssertTrue(app.buttons["开启自动朗读"].waitForExistence(timeout: 3), "自动朗读应可再次关闭")

        // 菜单按钮 → HTML 侧边栏打开 → 原生按钮变为关闭（xmark）
        menu.tap()
        let close = app.buttons["关闭边栏"]
        XCTAssertTrue(close.waitForExistence(timeout: 3), "打开侧边栏后原生按钮应变为关闭边栏")
        attachScreenshot("03-native-topbar-sidebar-open")
        close.tap()
        XCTAssertTrue(app.buttons["打开边栏"].waitForExistence(timeout: 3), "关闭侧边栏后应恢复菜单按钮")

        // 原生新对话按钮触发 React newChat；欢迎语应重新可见
        let welcome = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "欢迎回来", "Welcome back")).firstMatch
        app.buttons["开启新对话"].tap()
        XCTAssertTrue(welcome.waitForExistence(timeout: 5), "点击原生新对话后应回到欢迎页")

        // 原生顶栏标题与菜单按钮不重叠（字体/布局稳定）
        let title = app.staticTexts["Chat Demo"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5), "原生标题 Chat Demo 应可见")
        XCTAssertGreaterThan(title.frame.minX, app.buttons["打开边栏"].frame.maxX - 1, "标题不应与左侧菜单按钮重叠")
        attachScreenshot("04-native-topbar-after-new-chat")

        // 打开设置（从 Web 侧边栏进入）时原生顶栏应隐藏，关闭后恢复
        app.buttons["打开边栏"].tap()
        let settings = app.buttons["设置"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5), "Web 侧边栏应包含设置按钮")
        settings.tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.buttons["关闭边栏"], handler: nil)
        waitForExpectations(timeout: 5)
        attachScreenshot("05-settings-overlay-native-bar-hidden")
        let closeSettings = app.buttons["关闭"].firstMatch
        XCTAssertTrue(closeSettings.waitForExistence(timeout: 5))
        closeSettings.tap()
        XCTAssertTrue(app.buttons["打开边栏"].waitForExistence(timeout: 5), "关闭设置后原生顶栏应恢复")
    }
}