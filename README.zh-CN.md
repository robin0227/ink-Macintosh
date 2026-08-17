# ink Macintosh

[English](README.md) | 简体中文

`ink Macintosh` 是一个面向 Xteink X3 和 CrossMux AirPage 的原生 macOS 配套应用，可以把闲置的电子墨水阅读器变成自动刷新的复古桌搭显示板，用于显示 Codex 额度、Home Assistant 家庭看板、天气、待办事项和周历。

本项目围绕 [0x1abin/crossmux](https://github.com/0x1abin/crossmux) 提供的 AirPage 工作流设计：固件显示配对二维码，接收四级灰度图片，并通过 AirPage/MQTT 触发刷新。本应用负责生成图片并推送到已配对设备，不会替换或修改 CrossMux 固件。

当前应用版本：`1.2.0`（Build `39`）· *Reprised by Shawn Rain ✨*。

## 功能

- **Home Assistant 家庭看板**：通过标准 REST API 与长期访问令牌（Long-Lived Access Token）连接本地或远程 Home Assistant 实例；支持多维加权智能匹配室内温湿度传感器（兼容米家温湿度计等第三方集成），显示实时温度、湿度、照明设备开启统计（`💡 3 / 8 开启`）以及空调、开关、门窗传感器、全屋功耗等关键设备状态。未配置或离线时优雅呈现演示数据。
- **全链路曲率连续贝塞尔曲线（Squircle / G2 平滑圆角）**：像素渲染引擎底层与所有 UI 面板全面采用 Apple 标志性的三次贝塞尔超椭圆平滑圆角算法，消除了传统圆角的曲率突变，带来极致温润的硬件级视觉质感。
- **撤销与重做（⌘Z / ⇧⌘Z）**：排版编辑器全面支持拖拽组件、调整尺寸、显示隐藏、层级变更等操作的随时撤销与重做。
- **组件全维度响应式自适应排版**：所有卡片内部均支持根据自由拖拽的宽高进行流式自适应排版与动态字号分配，标题栏系统规范严格统一（34px / 20pt 字体 / 20×20 关闭框）。
- **Codex 额度板**：通过本机官方 Codex app-server 读取官方 `rateLimits` 数据，显示剩余、已用和重置时间。
- **官方浏览器授权**：将 ChatGPT OAuth/Passkey 登录交给 Safari 或 Chrome，不读取浏览器 Cookie、密码或 `~/.codex/auth.json`。
- **天气板**：可选择城市或地址，默认北京；使用 Open-Meteo，不需要 API Key。
- **天气图标**：基于开源 [Tabler Icons](https://github.com/tabler/tabler-icons) 的天气 SVG 几何结构重新绘制，并针对四级灰度电子墨水屏做了圆润单色优化。
- **待办事项板**：支持手动待办事项，也支持读取 Apple「提醒事项」中的未完成提醒，可选择列表并刷新。
- **周历**：默认从周一开始，并突出显示当前日期。
- **智能吸附与触觉震动反馈**：类 iWork / Keynote 的多维智能吸附（画布边界、中心、其他窗口各边缘与中心、标准间距），配有对齐辅助参考线与触控板震动反馈（`NSHapticFeedbackManager`）。
- **自适应动态预览与对齐排版**：响应式双栏设计，确保在任何窗口尺寸下动态预览画布 100% 完整显示且永不截断；支持 1~5 个窗口任意组合的一键网格完美对齐排版。
- **灵活排版**：支持竖屏 `528×792` 和横屏 `792×528`，窗口支持矩形/方形、Live Preview 自由拖动和缩放、重叠、层级调整、命名布局保存，以及顶部菜单文字和图标自定义。
- **四级灰度输出**：生成适用于 X3/AirPage 的 2 bit/pixel BMP，支持白底黑字和黑底白字（色彩反转）两种色彩模式。
- **Codex 宠物静帧**：读取本机当前选中的 Codex 宠物，并放在显示板最底层。
- **设备配对**：支持摄像头扫码、图片识别和手动填写 16 位 AirPage ID；二维码内容包含 X3/X4 型号时会自动识别。
- **稳定推送**：通过 HTTPS 上传 BMP，再通过 MQTT 发送刷新通知，支持 QoS 1/PUBACK；刷新失败后自动重试。
- **菜单栏模式**：隐藏主窗口后仍可在后台自动刷新，并从 Mac 菜单栏重新打开主窗口。

## 兼容性

- macOS 13 或更高版本
- Apple Silicon Mac（`arm64` 构建）
- 使用 CrossMux/AirPage 工作流的 Xteink X3
- 配对和排版界面提供 X4 型号选择；实际传输细节取决于设备固件和 AirPage 服务
- 设备 AirPage 页面或二维码提供的 16 位设备 ID
- 可选：Home Assistant 2023+ 实例与 Long-Lived Access Token

## 下载

仓库中包含最新的 Apple Silicon 安装包：

- [ink-Macintosh-macOS-arm64.zip](Build/ink-Macintosh-macOS-arm64.zip)

解压后打开 `ink Macintosh.app`。应用使用本地开发签名；如果 macOS 显示 Gatekeeper 警告，可以在 Finder 中右键选择「打开」，或在系统设置中允许打开。

## 快速开始

1. 在 Xteink 设备上安装支持 AirPage 的 CrossMux 固件，连接 Wi-Fi，并打开设备上的 AirPage 配对页面。
2. 打开 `ink Macintosh`，进入「设备配对」。
3. 点击「摄像头扫码」，将 Mac 摄像头对准设备上的二维码。
4. 在「Codex 授权」中点击「登录 / 刷新额度」，完成官方浏览器登录。
5. 在「家庭看板」（可选）中输入 Home Assistant 地址与 Long-Lived Token，绑定温湿度传感器与关键设备。
6. 在「天气位置」中输入城市或地址，也可以保持默认的北京。
7. 在「显示板」中选择竖屏或横屏，勾选需要的显示窗口，通过智能吸附自由拖拽/缩放，或点击「自动排版」一键对齐。
8. 点击「立即推送」，或开启自动刷新。

## 从源码构建

项目使用 macOS Command Line Tools，不需要完整的 Xcode 工程。

```sh
zsh Scripts/build_app.sh
zsh Scripts/run_smoke_tests.sh
```

构建产物：

```text
Build/ink Macintosh.app
```

构建脚本会面向 Apple Silicon macOS 13+ 编译 SwiftUI/AppKit 应用，链接 AppKit、SwiftUI、EventKit、AVFoundation、Vision 和 ImageIO，复制应用图标与隐私权限说明，并使用本地开发签名。

## 项目结构

```text
Sources/        SwiftUI 界面、像素渲染器、Home Assistant/AirPage/MQTT 服务、Codex 集成
Scripts/        构建、预览导出、烟雾测试和图标生成脚本
Resources/      应用图标源文件和 ink Macintosh 图像
Info.plist      应用信息及摄像头/提醒事项权限说明
VERSION         营销版本号
BUILD_NUMBER    构建号
```

## 隐私和网络行为

- Codex 授权和额度读取交给本机官方 Codex app-server 处理。应用不会收集或上传 ChatGPT 密码、浏览器 Cookie 或 `auth.json`。
- Home Assistant 通信仅通过本地直接向配置的实例地址发起 REST 请求（`/api/` 与 `/api/states`），Token 和配置仅保存在本地偏好设置。
- 生成的显示图片会上传到配置的 AirPage HTTPS 地址，随后向已配对设备发送 MQTT 刷新通知。
- 天气请求发送到 Open-Meteo；Apple「提醒事项」访问是可选的，并由 macOS 权限控制。
- 本仓库不包含凭据、访问令牌或个人设备 ID。

## 上游项目和许可证

CrossMux 由上游社区维护，项目地址为 [0x1abin/crossmux](https://github.com/0x1abin/crossmux)，固件项目使用 MIT License。`ink Macintosh` 是独立的 macOS 配套应用，使用 AirPage 协议/工作流，并非 CrossMux 官方组件。

原项目由 [Robin 0227](https://github.com/robin0227/ink-Macintosh) 开发，由 [Shawn Rain](https://github.com/ShawnRn) 进行重制与功能扩展。

本仓库使用 MIT License，详见 [LICENSE](LICENSE)。
