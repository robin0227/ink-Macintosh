# ink Macintosh

[English](README.md) | 简体中文

`ink Macintosh` 是一个面向 Xteink X3 和 CrossMux AirPage 的原生 macOS 配套应用，可以把闲置的电子墨水阅读器变成自动刷新的桌搭显示板，用于显示 Codex 额度、天气、待办事项和周历。

本项目围绕 [0x1abin/crossmux](https://github.com/0x1abin/crossmux) 提供的 AirPage 工作流设计：固件显示配对二维码，接收四级灰度图片，并通过 AirPage/MQTT 触发刷新。本应用负责生成图片并推送到已配对设备，不会替换或修改 CrossMux 固件。

当前应用版本：`1.1.15`（Build `34`）。

## 功能

- Codex 额度板：通过本机官方 Codex app-server 读取官方 `rateLimits` 数据，显示剩余、已用和重置时间。
- 官方浏览器授权：将 ChatGPT OAuth/Passkey 登录交给 Safari 或 Chrome，不读取浏览器 Cookie、密码或 `~/.codex/auth.json`。
- 天气板：可选择城市或地址，默认北京；使用 Open-Meteo，不需要 API Key。
- 天气图标：重新绘制了晴天、少云、多云、雾、雨、雪和雷雨的圆润单色图标，视觉参考了 [SVGLOGO 气象预警图标集合](https://svglogo.top/directory/%E6%B0%94%E8%B1%A1%E9%A2%84%E8%AD%A6)，但应用不直接打包站点原始 SVG。
- 待办事项板：支持手动待办事项，也支持读取 Apple「提醒事项」中的未完成提醒，可选择列表并刷新。
- 周历：默认从周一开始，并突出显示当前日期。
- 灵活排版：支持竖屏 `528×792` 和横屏 `792×528`，窗口支持矩形/方形、Live Preview 拖动和缩放、重叠、层级调整、命名布局保存，以及顶部菜单文字和图标自定义。
- 四级灰度输出：生成适用于 X3/AirPage 的 2 bit/pixel BMP，支持白底黑字和黑底白字两种色彩模式。
- Codex 宠物静帧：读取本机当前选中的 Codex 宠物，并放在显示板最底层。
- 设备配对：支持摄像头扫码、图片识别和手动填写 16 位 AirPage ID；二维码内容包含 X3/X4 型号时会自动识别。
- 稳定推送：通过 HTTPS 上传 BMP，再通过 MQTT 发送刷新通知，支持 QoS 1/PUBACK；刷新失败后 10 秒重试，最多重试两次。
- 菜单栏模式：隐藏主窗口后仍可在后台自动刷新，并从 Mac 菜单栏重新打开主窗口。

## 兼容性

- macOS 13 或更高版本
- Apple Silicon Mac（`arm64` 构建）
- 使用 CrossMux/AirPage 工作流的 Xteink X3
- 配对和排版界面提供 X4 型号选择；实际传输细节取决于设备固件和 AirPage 服务
- 设备 AirPage 页面或二维码提供的 16 位设备 ID

## 下载

仓库中包含最新的 Apple Silicon 安装包：

- [ink-Macintosh-macOS-arm64.zip](Build/ink-Macintosh-macOS-arm64.zip)

解压后打开 `ink Macintosh.app`。应用使用本地开发签名；如果 macOS 显示 Gatekeeper 警告，可以在 Finder 中右键选择「打开」，或在系统设置中允许打开。

## 快速开始

1. 在 Xteink 设备上安装支持 AirPage 的 CrossMux 固件，连接 Wi-Fi，并打开设备上的 AirPage 配对页面。
2. 打开 `ink Macintosh`，进入「设备配对」。
3. 点击「摄像头扫码」，将 Mac 摄像头对准设备上的二维码。首次使用会请求摄像头权限，也可以使用图片识别或手动输入 ID。
4. 在「Codex 授权」中点击「登录 / 刷新额度」，完成官方浏览器登录；本机会由官方 Codex app-server 向应用提供额度摘要。
5. 在「天气位置」中输入城市或地址，也可以保持默认的北京。
6. 在「显示板」中选择竖屏或横屏，勾选需要的显示板，然后在 Live Preview 中调整位置、尺寸和层级。
7. 点击「立即推送」，或开启自动刷新。推送失败后会等待 10 秒重试；达到重试次数后，下一次自动刷新周期会重新获取数据并推送。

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
Sources/        SwiftUI 界面、渲染器、AirPage/MQTT 服务、Codex 集成
Scripts/        构建、预览导出、烟雾测试和图标生成脚本
Resources/      应用图标源文件和 ink Macintosh 图像
Info.plist      应用信息及摄像头/提醒事项权限说明
VERSION         营销版本号
BUILD_NUMBER    构建号
```

## 隐私和网络行为

- Codex 授权和额度读取交给本机官方 Codex app-server 处理。应用不会收集或上传 ChatGPT 密码、浏览器 Cookie 或 `auth.json`。
- 生成的显示图片会上传到配置的 AirPage HTTPS 地址，随后向已配对设备发送 MQTT 刷新通知。
- AirPage 设备 ID 和排版设置保存在应用本地偏好设置中。
- 天气请求发送到 Open-Meteo；Apple「提醒事项」访问是可选的，并由 macOS 权限控制。
- 本仓库不包含凭据、访问令牌或个人设备 ID。

## 上游项目和许可证

CrossMux 由上游社区维护，项目地址为 [0x1abin/crossmux](https://github.com/0x1abin/crossmux)，固件项目使用 MIT License。`ink Macintosh` 是独立的 macOS 配套应用，使用 AirPage 协议/工作流，并非 CrossMux 官方组件。

本仓库使用 MIT License，详见 [LICENSE](LICENSE)。
