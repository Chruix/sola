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

    /// 验证对齐 ChatGPT iOS 后的原生顶栏（菜单圆钮 + 欢迎态语音/无痕胶囊）及与 Web 双向联动。
    func testNativeTopBarControlsAndBridge() throws {
        let menu = app.buttons["打开边栏"]
        XCTAssertTrue(menu.waitForExistence(timeout: 20), "原生菜单按钮应出现")
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 20), "WebView 应加载完成")

        let startVoice = app.buttons["开始语音对话"]
        let ghostToggle = app.buttons["无痕对话"]
        XCTAssertTrue(startVoice.waitForExistence(timeout: 5), "右侧开始语音按钮应可见")
        XCTAssertTrue(ghostToggle.waitForExistence(timeout: 5), "右侧无痕对话按钮应可见")
        XCTAssertGreaterThan(startVoice.frame.minX, menu.frame.maxX - 1, "右侧胶囊不应与左侧菜单重叠")
        attachScreenshot("01-native-topbar-welcome")

        // 无痕开关切换
        ghostToggle.tap()
        let exitGhost = app.buttons["退出无痕对话"]
        XCTAssertTrue(exitGhost.waitForExistence(timeout: 3), "开启无痕后标签应切为退出无痕对话")
        exitGhost.tap()
        XCTAssertTrue(app.buttons["无痕对话"].waitForExistence(timeout: 3), "无痕状态应可关闭")

        // 菜单按钮 → HTML 侧边栏打开 → 原生按钮变为关闭（xmark）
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

    /// 欢迎页顶栏语音进入沉浸语音模式（顶栏切为语音设置，底栏按住说话），点击退出可返回文字输入。
    func testDirectPortWelcomeVoiceAndComposer() throws {
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 20), "WebView 应加载完成")
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 15) || app.textViews.firstMatch.waitForExistence(timeout: 15), "欢迎页输入区应渲染完成")
        let startVoice = app.buttons["开始语音对话"]
        XCTAssertTrue(startVoice.waitForExistence(timeout: 15), "欢迎页顶栏应有开始语音对话按钮")
        attachScreenshot("10-direct-port-welcome")
        startVoice.tap()
        XCTAssertTrue(app.buttons["语音设置"].waitForExistence(timeout: 8), "进入语音模式后右侧应显示语音设置")
        XCTAssertTrue(app.buttons["按住说话"].waitForExistence(timeout: 8), "沉浸语音底栏应显示按住说话麦克风按钮")
        attachScreenshot("11-direct-port-voice-mode")
        let keyboard = app.buttons["切换至键盘"]
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "语音模式应能点击退出回到键盘")
        keyboard.tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5) || app.textViews.firstMatch.waitForExistence(timeout: 5), "应回到文字输入")
    }
}
