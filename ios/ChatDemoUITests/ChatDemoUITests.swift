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

    /// 验证对齐 chatgpt-ios-ui 后的原生顶栏（空白态分段胶囊 + 右侧圆钮）及与 Web 双向联动。
    func testNativeTopBarControlsAndBridge() throws {
        let menu = app.buttons["打开边栏"]
        XCTAssertTrue(menu.waitForExistence(timeout: 20), "原生菜单按钮应出现")
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 20), "WebView 应加载完成")

        // 空白态原生分段胶囊（对话 / 语音）与右侧单圆钮
        let chatTab = app.buttons["对话"]
        let voiceTab = app.buttons["语音"]
        let autoReadOn = app.buttons["开启自动朗读"]
        XCTAssertTrue(chatTab.waitForExistence(timeout: 5), "原生分段「对话」应可见")
        XCTAssertTrue(voiceTab.waitForExistence(timeout: 5), "原生分段「语音」应可见")
        XCTAssertTrue(autoReadOn.waitForExistence(timeout: 5), "右侧自动朗读圆钮应可见")
        XCTAssertGreaterThan(chatTab.frame.minX, menu.frame.maxX - 1, "分段控件不应与左侧菜单重叠")
        XCTAssertGreaterThan(autoReadOn.frame.minX, voiceTab.frame.maxX - 1, "右侧自动朗读不应与分段控件重叠")
        attachScreenshot("01-native-topbar-welcome")

        // 原生分段「语音」→ WebView 进入「按住说话」；切回「对话」恢复输入框
        voiceTab.tap()
        XCTAssertTrue(app.buttons["按住说话"].waitForExistence(timeout: 5), "点击原生语音分段后应进入按住说话模式")
        attachScreenshot("02-native-topbar-voice-tab")
        chatTab.tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5) || app.textViews.firstMatch.waitForExistence(timeout: 5), "切回对话后应恢复输入框")

        // 自动朗读：原生按钮点击 → React 状态 → nativeState 回传 → 图标/可访问性标签切换
        autoReadOn.tap()
        let autoReadOff = app.buttons["关闭自动朗读"]
        XCTAssertTrue(autoReadOff.waitForExistence(timeout: 3), "自动朗读开启后按钮应变为关闭自动朗读")
        attachScreenshot("03-native-topbar-autoread-on")
        autoReadOff.tap()
        XCTAssertTrue(app.buttons["开启自动朗读"].waitForExistence(timeout: 3), "自动朗读应可再次关闭")

        // 菜单按钮 → HTML 侧边栏打开 → 原生按钮变为关闭（xmark），分段与右侧按钮收起
        menu.tap()
        let close = app.buttons["关闭边栏"]
        XCTAssertTrue(close.waitForExistence(timeout: 3), "打开侧边栏后原生按钮应变为关闭边栏")
        attachScreenshot("04-native-topbar-sidebar-open")
        close.tap()
        XCTAssertTrue(app.buttons["打开边栏"].waitForExistence(timeout: 3), "关闭侧边栏后应恢复菜单按钮")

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

    /// 欢迎页 CTA 进入真实按住说话，切换键盘可返回。
    func testDirectPortWelcomeVoiceAndComposer() throws {
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 20), "WebView 应加载完成")
        let voiceCTA = app.buttons["开始语音对话"]
        XCTAssertTrue(voiceCTA.waitForExistence(timeout: 15), "欢迎页应有开始语音对话 CTA")
        attachScreenshot("10-direct-port-welcome")
        voiceCTA.tap()
        XCTAssertTrue(app.buttons["按住说话"].waitForExistence(timeout: 5), "点 CTA 后应进入按住说话模式")
        attachScreenshot("11-direct-port-voice-mode")
        let keyboard = app.buttons["切换至键盘"]
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "语音模式应能切回键盘")
        keyboard.tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5) || app.textViews.firstMatch.waitForExistence(timeout: 5), "应回到文字输入")
    }
}
