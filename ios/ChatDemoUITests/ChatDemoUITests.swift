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

        // 输入框默认处于单行极简紧凑胶囊态，点击后平滑展开为多行 TextView
        let focusComposer = app.buttons["发消息或按住说话"]
        XCTAssertTrue(focusComposer.waitForExistence(timeout: 5), "底部紧凑输入胶囊应渲染完成")
        focusComposer.tap()
        let composerTV = app.textViews["messageComposer"]
        XCTAssertTrue(composerTV.waitForExistence(timeout: 5), "聚焦后应平滑切换为 UIKit SolaComposerTextView")
        // 点击欢迎画布收起键盘回到紧凑态
        app.staticTexts["欢迎回来，想从哪里开始？"].tap()

        // 点击思考深度仪表盘弹出 ModelEffortSheet（展示模型返回挡位 low/high/max 与自定义入口）
        let gauge = app.buttons["模型与思考"]
        XCTAssertTrue(gauge.waitForExistence(timeout: 5), "底部思考仪表盘按钮应可见")
        gauge.tap()
        XCTAssertTrue(app.staticTexts["模型与思考"].waitForExistence(timeout: 5), "应弹出模型与思考调节面板")
        let maxBtn = app.buttons["极限"]
        XCTAssertTrue(maxBtn.waitForExistence(timeout: 3), "应按模型实际返回展示“极限”挡位")
        maxBtn.tap()
        XCTAssertTrue(app.buttons["自定义挡位"].exists, "应提供自定义思考挡位入口")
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

        tapSettingsRow("对话与输入")
        XCTAssertTrue(app.navigationBars["对话与输入"].waitForExistence(timeout: 5), "应 Push 到对话与输入页")
        XCTAssertTrue(app.switches["键盘右下角回车直接发送消息"].waitForExistence(timeout: 3), "应包含回车发送开关")
        attachScreenshot("05-native-settings-chat")

        tapSettingsRow("所在地区与实时时间")
        XCTAssertTrue(app.navigationBars["所在地区设置"].waitForExistence(timeout: 5), "应 Push 到所在地区设置页")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "当前本地日期与时间")).firstMatch.waitForExistence(timeout: 3), "应实时展示本地日期时间与地区上下文")
        attachScreenshot("05a-native-settings-location")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["对话与输入"].waitForExistence(timeout: 5))

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("外观与字体")
        XCTAssertTrue(app.navigationBars["外观与字体"].waitForExistence(timeout: 5), "应 Push 到外观与字体页")
        let amberBtn = app.buttons["琥珀"]
        XCTAssertTrue(amberBtn.waitForExistence(timeout: 5))
        amberBtn.tap()
        attachScreenshot("05b-native-settings-appearance")
        let monoBtn = app.buttons["素墨"]
        if monoBtn.exists { monoBtn.tap() }

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("模型与 API")
        XCTAssertTrue(app.navigationBars["模型与 API"].waitForExistence(timeout: 5), "应 Push 到模型与 API 页")
        attachScreenshot("06-native-settings-api")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("个性化与提示词库")
        XCTAssertTrue(app.navigationBars["个性化与提示词库"].waitForExistence(timeout: 5), "应 Push 到个性化与提示词库页")
        attachScreenshot("06c-native-settings-prompts")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5), "应返回设置首页")

        tapSettingsRow("数据与安全")
        XCTAssertTrue(app.navigationBars["数据与安全"].waitForExistence(timeout: 5), "应 Push 到数据与安全页")
        attachScreenshot("06d-native-settings-data")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        let closeSettings = app.buttons["关闭"]
        XCTAssertTrue(closeSettings.waitForExistence(timeout: 5))
        closeSettings.tap()
        // 从侧栏进入设置，关闭设置后应回到已打开的侧栏
        let backToDrawer = app.buttons["关闭边栏"]
        XCTAssertTrue(backToDrawer.waitForExistence(timeout: 5), "关闭设置后应回到打开的侧栏")
        backToDrawer.tap()
        XCTAssertTrue(app.buttons["打开边栏"].waitForExistence(timeout: 5), "关闭边栏后应回到主界面")
    }

    /// 验证输入区右下角语音按钮进入原生语音界面并可切换回键盘。
    func testNativeVoiceMode() throws {
        let startVoice = app.buttons["开始语音"]
        XCTAssertTrue(startVoice.waitForExistence(timeout: 15), "右下角开始语音按钮应可见")
        startVoice.tap()

        let voiceSettingsBtn = app.buttons["语音设置"]
        XCTAssertTrue(voiceSettingsBtn.waitForExistence(timeout: 5), "进入语音模式后右上应显示语音设置")
        XCTAssertTrue(app.buttons["按住说话"].waitForExistence(timeout: 5), "语音界面应显示控制按钮")
        attachScreenshot("07-native-voice-mode")

        voiceSettingsBtn.tap()
        XCTAssertTrue(app.staticTexts["语音通话设置"].waitForExistence(timeout: 3), "应弹出语音模式内置设置卡")
        app.buttons["完成"].tap()

        let backToKeyboard = app.buttons["切换至键盘"]
        XCTAssertTrue(backToKeyboard.waitForExistence(timeout: 5))
        backToKeyboard.tap()
        XCTAssertTrue(app.buttons["无痕对话"].waitForExistence(timeout: 5), "退出语音模式后应恢复欢迎态顶栏")
    }

    /// 验证深色模式整体协调性、智能搜索开关颜色及非纯色背景无状态栏割裂。
    func testDarkModeVisualHarmonyAndAmbientBackground() throws {
        let menu = app.buttons["打开边栏"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        menu.tap()

        let settingsBtn = app.buttons["设置"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5))

        tapSettingsRow("外观与字体")
        XCTAssertTrue(app.navigationBars["外观与字体"].waitForExistence(timeout: 5))

        // 切换为深色模式 + 暮蓝微雾氛围背景
        let themeMenu = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "主题模式")).firstMatch
        if themeMenu.waitForExistence(timeout: 3) {
            themeMenu.tap()
            let darkOpt = app.buttons["深色"]
            if darkOpt.waitForExistence(timeout: 3) {
                darkOpt.tap()
            }
        }
        let mistBg = app.buttons["暮蓝微雾"]
        if mistBg.waitForExistence(timeout: 3) {
            mistBg.tap()
        }
        attachScreenshot("08-dark-settings-appearance")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5))
        app.buttons["关闭"].tap()

        let closeDrawer = app.buttons["关闭边栏"]
        if closeDrawer.waitForExistence(timeout: 3) {
            closeDrawer.tap()
        }
        XCTAssertTrue(app.buttons["打开边栏"].waitForExistence(timeout: 5))
        attachScreenshot("09-dark-ambient-welcome")

        // 在深色模式下验证「模型与思考」底部面板与智能搜索开关视觉状态
        let gauge = app.buttons["模型与思考"]
        XCTAssertTrue(gauge.waitForExistence(timeout: 5))
        gauge.tap()
        let searchSwitch = app.switches["智能搜索"]
        XCTAssertTrue(searchSwitch.waitForExistence(timeout: 5))
        if (searchSwitch.value as? String) != "1" {
            searchSwitch.tap()
        }
        attachScreenshot("10-dark-model-effort-toggles")
        app.buttons["完成"].tap()
    }
}
