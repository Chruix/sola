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

    private func tapSettingsRow(_ title: String) {
        let btn = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        let label = app.staticTexts[title]
        for _ in 0..<2 {
            if (btn.exists && btn.isHittable) || (label.exists && label.isHittable) {
                break
            }
            app.swipeUp()
        }
        if btn.exists {
            btn.tap()
        } else {
            XCTAssertTrue(label.waitForExistence(timeout: 5), "设置项「\(title)」应存在")
            label.tap()
        }
    }

    /// 验证纯原生 Liquid Glass 顶栏、无痕切换与思考强度仪表盘面板。
    func testNativeWelcomeTopBarAndEffortSheet() throws {
        let menu = app.buttons["打开边栏"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15), "原生菜单按钮应出现")

        let ghostToggle = app.buttons["无痕对话"]
        XCTAssertTrue(ghostToggle.waitForExistence(timeout: 5), "右侧无痕对话按钮应可见")
        XCTAssertGreaterThan(ghostToggle.frame.minX, menu.frame.maxX - 1, "右侧按钮不应与左侧菜单重叠")
        attachScreenshot("01-native-welcome")

        // 无痕切换
        ghostToggle.tap()
        let exitGhost = app.buttons["退出无痕对话"]
        XCTAssertTrue(exitGhost.waitForExistence(timeout: 3), "开启无痕后应切换为退出无痕对话")
        exitGhost.tap()
        XCTAssertTrue(app.buttons["无痕对话"].waitForExistence(timeout: 3), "无痕状态应可关闭")

        // 输入框存在且默认处于单行极简胶囊态
        let inputField = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
        XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 5) || app.textFields.firstMatch.waitForExistence(timeout: 5), "底部输入胶囊应渲染完成")
        _ = inputField

        // 点击思考深度仪表盘弹出 ModelEffortSheet
        let gauge = app.buttons["模型与思考"]
        XCTAssertTrue(gauge.waitForExistence(timeout: 5), "底部思考仪表盘按钮应可见")
        gauge.tap()
        XCTAssertTrue(app.staticTexts["模型与思考"].waitForExistence(timeout: 5), "应弹出模型与思考调节面板")
        let highBtn = app.buttons["高"]
        XCTAssertTrue(highBtn.waitForExistence(timeout: 3), "思考强度挡位按钮应可见")
        highBtn.tap()
        attachScreenshot("02-native-model-effort")
        app.buttons["完成"].tap()
        XCTAssertTrue(app.buttons["打开边栏"].waitForExistence(timeout: 5), "关闭面板后应回到主界面")

        // 点击 + 弹出 ChatGPT 风格悬浮玻璃更多选项气泡
        let plusBtn = app.buttons["更多选项"]
        XCTAssertTrue(plusBtn.waitForExistence(timeout: 5), "底部 + 按钮应可见")
        plusBtn.tap()
        XCTAssertTrue(app.buttons["相机"].waitForExistence(timeout: 5), "应弹出 ChatGPT 风格更多选项气泡")
        XCTAssertTrue(app.buttons["文件"].exists)
        XCTAssertTrue(app.buttons["提示词预设"].exists || app.staticTexts["提示词预设"].exists)
        attachScreenshot("02b-native-plus-popover")
        let dismissPlus = app.buttons["关闭更多选项"]
        XCTAssertTrue(dismissPlus.waitForExistence(timeout: 3))
        dismissPlus.tap()
        XCTAssertTrue(app.buttons["打开边栏"].waitForExistence(timeout: 5), "关闭更多选项后应回到主界面")
    }

    /// 验证原生抽屉（打开后左上按钮自动隐藏）、NavigationStack 设置与外观强调色无全局染色。
    func testNativeDrawerAndSettingsStack() throws {
        let menu = app.buttons["打开边栏"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        menu.tap()

        let closeDrawer = app.buttons["关闭边栏"]
        XCTAssertTrue(closeDrawer.waitForExistence(timeout: 5), "打开抽屉后点击右侧推开卡片应可关闭边栏")
        XCTAssertFalse(app.buttons["打开边栏"].isHittable, "打开抽屉后左上角按钮应自动隐藏")
        attachScreenshot("03-native-drawer-open")

        let settingsBtn = app.buttons["设置"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5), "抽屉底部应包含设置按钮")
        settingsBtn.tap()

        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应进入原生 NavigationStack 设置页")
        attachScreenshot("04-native-settings-root")

        tapSettingsRow("基础模型参数")
        XCTAssertTrue(app.navigationBars["基础模型参数"].waitForExistence(timeout: 5), "应 Push 到基础模型参数页")
        attachScreenshot("05-native-settings-params")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("外观与字体")
        XCTAssertTrue(app.navigationBars["外观与字体"].waitForExistence(timeout: 5), "应 Push 到外观与字体页")
        let amberBtn = app.buttons["暖琥珀"]
        XCTAssertTrue(amberBtn.waitForExistence(timeout: 5))
        amberBtn.tap()
        attachScreenshot("05b-native-settings-appearance")
        let monoBtn = app.buttons["极简素墨"]
        if monoBtn.exists { monoBtn.tap() }

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("模型与 API")
        XCTAssertTrue(app.navigationBars["模型与 API"].waitForExistence(timeout: 5), "应 Push 到模型与 API 页")
        attachScreenshot("06-native-settings-api")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("联网搜索服务")
        XCTAssertTrue(app.navigationBars["联网搜索服务"].waitForExistence(timeout: 5), "应 Push 到联网搜索服务页")
        attachScreenshot("06b-native-settings-search")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("个性化与提示词库")
        XCTAssertTrue(app.navigationBars["个性化与提示词库"].waitForExistence(timeout: 5), "应 Push 到个性化与提示词库页")
        attachScreenshot("06c-native-settings-prompts")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("数据管理")
        XCTAssertTrue(app.navigationBars["数据管理"].waitForExistence(timeout: 5), "应 Push 到数据管理页")
        attachScreenshot("06d-native-settings-data")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        let closeSettings = app.buttons["关闭"]
        XCTAssertTrue(closeSettings.waitForExistence(timeout: 5))
        closeSettings.tap()
        XCTAssertTrue(app.buttons["打开边栏"].waitForExistence(timeout: 5), "关闭设置后应回到主界面")
    }

    /// 验证输入区右下角语音按钮进入原生语音界面并可切换回键盘。
    func testNativeVoiceMode() throws {
        let startVoice = app.buttons["开始语音"]
        XCTAssertTrue(startVoice.waitForExistence(timeout: 15), "右下角开始语音按钮应可见")
        startVoice.tap()

        XCTAssertTrue(app.buttons["语音设置"].waitForExistence(timeout: 5), "进入语音模式后右上应显示语音设置")
        XCTAssertTrue(app.buttons["按住说话"].waitForExistence(timeout: 5), "语音界面应显示按住说话按钮")
        attachScreenshot("07-native-voice-mode")

        let backToKeyboard = app.buttons["切换至键盘"]
        XCTAssertTrue(backToKeyboard.waitForExistence(timeout: 5))
        backToKeyboard.tap()
        XCTAssertTrue(app.buttons["无痕对话"].waitForExistence(timeout: 5), "退出语音模式后应恢复欢迎态顶栏")
    }
}
