# 有解 · iPhone 0.10.0

有解履约协作的原生 SwiftUI 演示。仅含模拟数据，角色及权限用于交互验证。最低 iOS 17。系统支持时使用原生 Liquid Glass 标签栏和交互式胶囊按钮，旧系统使用磨砂材质。

0.10.0 样式重做：工作台式首页（大标题+日期+铃铛、一周日期条、一排四个数字小卡、勾选待办），期详情加交付进度时间线与封印交接票据，企业验收加手写签名与长按确认。界面组件来自 [SwiftPieces](https://swiftpieces.com/components)（单文件源码复制进 `Youjie/Components/`，保留原版权声明）：DateStrip、DoneSinks、StatusTimeline、HoldToConfirm、OutcomeScreen、QRCode、SignaturePad。组件为 MIT + Commons Clause 许可：可用于本应用（含商用），但不得单独出售或分发组件本身。

## 体验

按三类权限分配入口，用不同邮箱账号登录进入不同角色（均为演示账号，请勿输入真实密码）：

| 角色 | 邮箱 | 密码 | 进入后 |
|---|---|---|---|
| 有解内部 | internal@youjie.demo | YoujieInternal | 今日 / 需求 / 项目 / 消息 / 我的 |
| FDE | fde@youjie.demo | YoujieFDE | 今日 / 派单 / 项目 / 消息 / 我的 |
| 企业 | enterprise@youjie.demo | YoujieEnterprise | 首页 / 需求 / 项目 / 消息 / 我的 |

- 登录页「填入演示账号」可直接填入上面任一账号；手机号验证码登录（演示码 246810）和旧示例账号 demo@example.com / YoujieDemo 仍进入 FDE。
- 右上角「切换账号」返回登录页。三个演示账号在同一台设备上共用项目记录。重新启动后可继续，重置演练会清除三方数据。
- 使用 FDE 账号进入「今日 → 补交报表验证材料 → 编辑补交草稿」，选择示例材料后核对并提交。
- 有解内部账号打开今日待办，审核通过后整理企业版，填写对外正文并确认转交。
- 企业账号进入首页核对企业版，可确认验收或向有解提出修改。运营可以重新整理企业版，或让 FDE 补交新版成果。
- 本地演示仅记录文件名，企业版单独填写正文。账号、金额和资料均为示例。角色切换用于验证界面与办理顺序。
- 采购对账示例支持企业和 FDE 分别确认安排。管理员登记、断网等辅助演练在 FDE 的「我的 → 偏好设置 → 演练控制」。

## 构建

使用 Xcode 26 或更新版本打开 Youjie.xcodeproj，选择 Youjie 目标。在设备上运行时，需自行配置与设备匹配的签名团队及应用标识。

GitHub Actions 的 Build Youjie iPhone 工作流支持手动运行，也会在 main 的工程、测试和构建配置变更后运行。Youjie-iPhone 构件含未签名的 arm64 设备 IPA 及 SHA-256 校验值。Youjie-preview 构件含模拟器截图。未签名 IPA 需要重新签名才能安装。

公开演示仅使用合成数据，日期、金额与分配方式均为示意。请勿导入任何真实业务资料。
