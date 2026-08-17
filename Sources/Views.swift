import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

private let paper = Color(red: 0.965, green: 0.955, blue: 0.915)
private let ink = Color(red: 0.10, green: 0.095, blue: 0.085)
private let orange = Color(red: 0.80, green: 0.30, blue: 0.12)

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var codexAuth: CodexAppServerController

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
                .background(paper.opacity(0.42))
        }
        .frame(minWidth: 960, minHeight: 620)
        .background(paper)
        .tint(orange)
        .accentColor(orange)
        .preferredColorScheme(.light)
        .toolbarBackground(paper, for: .windowToolbar)
        .toolbarBackground(.visible, for: .windowToolbar)
        .toolbarColorScheme(.light, for: .windowToolbar)
        .task {
            if model.weather.fetchedAt == nil {
                model.performUpdate()
            }
        }
        .sheet(isPresented: $model.showCodexBrowser) {
            CodexAuthorizationSheet(controller: codexAuth) { result in
                switch result {
                case .success(let snapshot): model.applyUsage(snapshot)
                case .failure(let error): model.lastError = error.localizedDescription
                }
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                PixelMark()
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("INK MACINTOSH")
                        .font(.system(size: 14, weight: .black, design: .monospaced))
                    Text("for XTEINK X3")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 20)

            Divider().overlay(ink.opacity(0.35))

            List(selection: $model.section) {
                Section("工作区") {
                    ForEach(AppSection.allCases) { section in
                        Label {
                            Text(section.title)
                        } icon: {
                            Image(systemName: section.systemImage)
                                .foregroundStyle(orange)
                        }
                            .tag(section)
                    }
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)

            Spacer(minLength: 12)
            VStack(alignment: .leading, spacing: 6) {
                Text("图片输出")
                    .font(.caption.weight(.bold))
                Text("528 × 792 · 2-bit BMP")
                    .font(.system(size: 11, design: .monospaced))
                Text("4 级灰度 · AirPage MQTT")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("Version \(appVersion)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("Reprised by Shawn Rain ✨")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .padding(18)
        }
        .frame(minWidth: 214)
        .background(paper)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1.10"
    }

    @ViewBuilder
    private var detail: some View {
        switch model.section {
        case .dashboard: DashboardView()
        case .codex: CodexSettingsView(auth: codexAuth)
        case .weather: WeatherSettingsView()
        case .homeAssistant: HomeAssistantSettingsView()
        case .device: DeviceSettingsView()
        }
    }
}

struct DashboardView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            HStack(alignment: .top, spacing: 20) {
                previewPanel
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                ScrollView(showsIndicators: true) {
                    VStack(spacing: 16) {
                        displayOptionsCard
                        quotaCard
                        homeAssistantCard
                        weatherCard
                        deliveryCard
                    }
                    .padding(.trailing, 2)
                }
                .frame(width: 390)
                .frame(maxHeight: .infinity)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(paper.opacity(0.42))
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text("显示板")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                Text("把 Codex 用量、日期和天气送到你的 Xteink X3。")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                model.performUpdate(manual: true)
            } label: {
                Label(model.isSending ? "推送中…" : "立即推送", systemImage: "paperplane.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(orange)
            .disabled(model.isSending)
            Button("导出 BMP") { model.exportPreview() }
                .buttonStyle(.bordered)
        }
    }

    private var previewPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("LIVE PREVIEW")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                Spacer()
                Text("X3 · \(model.displayLayout.orientation.title) · \(model.displayLayout.orientation.sizeText)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            GeometryReader { proxy in
                let availableWidth = max(proxy.size.width - 24, 60)
                let availableHeight = max(proxy.size.height - 24, 60)
                let canvasAspect = CGFloat(model.displayLayout.canvasWidth) / CGFloat(model.displayLayout.canvasHeight)

                let targetSize: CGSize = {
                    if availableWidth / availableHeight > canvasAspect {
                        return CGSize(width: availableHeight * canvasAspect, height: availableHeight)
                    } else {
                        return CGSize(width: availableWidth, height: availableWidth / canvasAspect)
                    }
                }()

                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
                    DisplayPreviewEditor()
                        .padding(14)
                }
                .frame(width: targetSize.width, height: targetSize.height)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text("4 级灰度 · AirPage BMP 上传；横屏传输时自动旋转到 X3 物理画布")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(paper).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(ink.opacity(0.14), lineWidth: 1)))
    }

    private var displayOptionsCard: some View {
        InfoCard(title: "DISPLAY LAYOUT", icon: "rectangle.3.group") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text("画布方向")
                        .font(.system(size: 12, design: .monospaced))
                    Picker("画布方向", selection: Binding(
                        get: { model.displayLayout.orientation },
                        set: { model.setDisplayOrientation($0) }
                    )) {
                        ForEach(DisplayOrientation.allCases) { orientation in
                            Label(orientation.title, systemImage: orientation.systemImage)
                                .tag(orientation)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 180)
                    Text("横屏预览会变为 792×528，推送时旋转为 X3 的 528×792 BMP")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    Text("图案色彩")
                        .font(.system(size: 12, design: .monospaced))
                    Picker("图案色彩", selection: Binding(
                        get: { model.displayLayout.palette },
                        set: { model.setDisplayPalette($0) }
                    )) {
                        ForEach(DisplayPalette.allCases) { palette in
                            Label(palette.title, systemImage: palette.systemImage)
                                .tag(palette)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 210)
                    Text("预览、导出和推送同步使用")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .center, spacing: 8) {
                    Text("勾选窗口后可拖动、重叠和调整大小（支持 ⌘Z 撤销 / ⇧⌘Z 重做）。")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        model.undo()
                    } label: {
                        Label("撤销", systemImage: "arrow.uturn.backward")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!model.canUndo)
                    .help("撤销上一步布局操作 (⌘Z)")

                    Button {
                        model.redo()
                    } label: {
                        Label("重做", systemImage: "arrow.uturn.forward")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!model.canRedo)
                    .help("重做下一步布局操作 (⇧⌘Z)")

                    Button("自动排版") {
                        model.autoArrangeDisplay()
                    }
                    .buttonStyle(.bordered)
                }

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Text("保存布局")
                            .font(.system(size: 12, design: .monospaced))
                        TextField("布局名称，例如：工作日", text: $model.displayPresetName)
                            .textFieldStyle(.roundedBorder)
                        Button("保存当前布局") {
                            model.saveDisplayPreset()
                        }
                        .buttonStyle(.bordered)
                    }
                    HStack(spacing: 8) {
                        Text("已保存布局")
                            .font(.system(size: 12, design: .monospaced))
                        Picker("已保存布局", selection: $model.selectedDisplayPresetID) {
                            Text("选择布局").tag("")
                            ForEach(model.displayPresets) { preset in
                                Text(preset.name).tag(preset.id)
                            }
                        }
                        .labelsHidden()
                        .frame(minWidth: 170)
                        Button("载入") {
                            model.loadSelectedDisplayPreset()
                        }
                        .buttonStyle(.bordered)
                        .disabled(model.selectedDisplayPresetID.isEmpty)
                        Button("删除") {
                            model.deleteSelectedDisplayPreset()
                        }
                        .buttonStyle(.borderless)
                        .disabled(model.selectedDisplayPresetID.isEmpty)
                    }
                }

                ForEach(DisplayItem.allCases) { item in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 12) {
                            Toggle(item.title, isOn: Binding(
                                get: { model.isDisplayItemVisible(item) },
                                set: { model.setDisplayItemVisible(item, visible: $0) }
                            ))
                            .toggleStyle(.checkbox)

                            Spacer()

                            Picker("尺寸", selection: Binding(
                                get: { model.displayWindow(item).shape },
                                set: { model.setDisplayShape($0, for: item) }
                            )) {
                                ForEach(DisplayShape.allCases) { shape in
                                    Text(shape.title).tag(shape)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 132)
                            .disabled(!model.isDisplayItemVisible(item))

                            HStack(spacing: 2) {
                                Button {
                                    model.moveDisplayItem(item, towardFront: false)
                                } label: {
                                    Image(systemName: "arrow.down")
                                }
                                .buttonStyle(.borderless)
                                .help("移到下一层")
                                .disabled(!model.isDisplayItemVisible(item))

                                Button {
                                    model.moveDisplayItem(item, towardFront: true)
                                } label: {
                                    Image(systemName: "arrow.up")
                                }
                                .buttonStyle(.borderless)
                                .help("移到上一层")
                                .disabled(!model.isDisplayItemVisible(item))
                            }

                            Text("L\(model.displayWindow(item).zIndex + 1)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }

                        if item == .todo && model.isDisplayItemVisible(.todo) {
                            VStack(alignment: .leading, spacing: 8) {
                                Toggle("读取 Apple 提醒事项", isOn: Binding(
                                    get: { model.useAppleReminders },
                                    set: { model.setUseAppleReminders($0) }
                                ))
                                .toggleStyle(.checkbox)

                                if model.useAppleReminders {
                                    HStack(spacing: 8) {
                                        Text("列表")
                                            .font(.system(size: 12, design: .monospaced))
                                        Picker("提醒事项列表", selection: Binding(
                                            get: { model.reminderListID },
                                            set: { model.setReminderListID($0) }
                                        )) {
                                            Text("全部列表").tag("")
                                            ForEach(model.reminderLists) { list in
                                                Text(list.title).tag(list.id)
                                            }
                                        }
                                        .labelsHidden()
                                        .frame(maxWidth: .infinity)
                                        Button("刷新") {
                                            model.refreshAppleReminders()
                                        }
                                        .buttonStyle(.bordered)
                                        .disabled(model.isLoadingReminders)
                                    }
                                    HStack(spacing: 6) {
                                        Text(model.reminderStatus)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                        if model.isLoadingReminders {
                                            ProgressView()
                                                .controlSize(.small)
                                        }
                                    }
                                } else {
                                    TextEditor(text: $model.todoText)
                                        .font(.system(size: 12, design: .monospaced))
                                        .frame(height: 70)
                                        .padding(4)
                                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(ink.opacity(0.18), lineWidth: 1))
                                        .onChange(of: model.todoText) { _ in
                                            model.persistSettings()
                                            model.rebuildPreview()
                                        }
                                }
                            }
                        }
                    }
                }

                Divider().overlay(ink.opacity(0.18))

                HStack(spacing: 12) {
                    Text("左上角图标")
                        .font(.system(size: 12, design: .monospaced))
                    TextField("", text: $model.displayLogo)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 90)
                        .onChange(of: model.displayLogo) { value in
                            let shortened = String(value.prefix(4))
                            if shortened != value { model.displayLogo = shortened }
                            model.persistSettings()
                            model.rebuildPreview()
                        }
                    Text("支持 、★ 等字符")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    Text("顶部菜单文字")
                        .font(.system(size: 12, design: .monospaced))
                    TextField("File   Edit   View   Label", text: $model.displayMenuText)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: model.displayMenuText) { value in
                            let shortened = String(value.prefix(48))
                            if shortened != value { model.displayMenuText = shortened }
                            model.persistSettings()
                            model.rebuildPreview()
                        }
                }

                Toggle("显示当前 Codex 宠物静帧（最底层）", isOn: $model.showPet)
                    .toggleStyle(.checkbox)
                    .onChange(of: model.showPet) { _ in
                        model.persistSettings()
                        model.rebuildPreview()
                    }
            }
        }
    }

    private var quotaCard: some View {
        InfoCard(title: "CODEX LIMITS", icon: "chevron.left.forwardslash.chevron.right") {
            HStack(alignment: .firstTextBaseline) {
                Text(model.usage.displayRemaining)
                    .font(.system(size: 42, weight: .black, design: .monospaced))
                Text("剩余")
                    .font(.headline)
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("已用 \(model.usage.displayUsed)")
                    if let secondary = model.usage.secondaryRemainingPercent {
                        Text("次级剩余 \(secondary)%")
                    }
                    Text("窗口 \(model.usage.windowSummary)")
                    Text(model.usage.resetText)
                }
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
            }
            ProgressView(value: Double(model.usage.remainingPercent ?? 0), total: 100)
                .tint(ink)
            Text(model.isAuthorized ? "已从官方 Codex rateLimits RPC 读取" : "尚未授权，显示板会使用占位符")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(model.isAuthorized ? .secondary : orange)
        }
    }

    private var homeAssistantCard: some View {
        InfoCard(title: "HOME ASSISTANT", icon: "house") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(model.haSnapshot.temperatureText)
                        .font(.system(size: 34, weight: .black, design: .monospaced))
                    Text(model.haSnapshot.temperatureName)
                        .font(.headline)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("湿度 \(model.haSnapshot.humidityText)")
                        Text("💡 \(model.haSnapshot.lightsSummary)")
                    }
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                }
                HStack {
                    Text(model.haSnapshot.isConfigured ? (model.haSnapshot.isOnline ? "已连接 Home Assistant" : "Home Assistant 离线") : "演示数据 (未配置)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(model.haSnapshot.isConfigured ? .secondary : orange)
                    Spacer()
                    Button("刷新") {
                        model.refreshHomeAssistant()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    private var weatherCard: some View {
        InfoCard(title: "WEATHER", icon: "cloud.sun") {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.weather.locationName)
                        .font(.headline)
                    Text(model.weather.condition)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(model.weather.temperatureText)
                    .font(.system(size: 34, weight: .black, design: .monospaced))
                Text(model.weather.rangeText)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var deliveryCard: some View {
        InfoCard(title: "DELIVERY", icon: "antenna.radiowaves.left.and.right") {
            HStack {
                Circle()
                    .fill(model.deviceIDIsValid ? Color.green : orange)
                    .frame(width: 9, height: 9)
                Text(model.deviceIDIsValid ? "已配对 · \(model.deviceID)" : "未配对设备")
                    .font(.system(size: 12, design: .monospaced))
                Spacer()
                Text(model.statusMessage)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Toggle("每 \(model.refreshMinutes) 分钟自动刷新", isOn: $model.autoRefresh)
                .onChange(of: model.autoRefresh) { _ in model.persistSettings() }
            Picker("间隔", selection: $model.refreshMinutes) {
                Text("5 分钟").tag(5)
                Text("10 分钟").tag(10)
                Text("15 分钟").tag(15)
                Text("30 分钟").tag(30)
            }
            .pickerStyle(.menu)
            .onChange(of: model.refreshMinutes) { _ in model.persistSettings() }
            Button {
                NSApp.hide(nil)
            } label: {
                Label("隐藏到菜单栏后台运行", systemImage: "menubar.arrow.down.rectangle")
            }
        }
    }
}

struct DisplayPreviewEditor: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        GeometryReader { proxy in
            let canvasSize = proxy.size
            let scaleX = canvasSize.width / CGFloat(model.displayLayout.canvasWidth)
            let scaleY = canvasSize.height / CGFloat(model.displayLayout.canvasHeight)

            ZStack(alignment: .topLeading) {
                if let data = model.previewData, let nsImage = NSImage(data: data) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: canvasSize.width, height: canvasSize.height)
                } else {
                    ProgressView()
                        .frame(width: canvasSize.width, height: canvasSize.height)
                }

                ForEach(model.displayLayout.visibleWindows) { window in
                    DisplayWindowOverlay(window: window, canvasSize: canvasSize)
                }

                ForEach(model.activeSnapGuides) { guide in
                    SnapGuideView(guide: guide, canvasSize: canvasSize)
                }

                if model.displayLayout.visibleWindows.isEmpty {
                    Text("请选择至少一个显示窗口")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .padding(8)
                        .background(paper.opacity(0.92))
                        .position(x: canvasSize.width / 2, y: canvasSize.height / 2)
                }
            }
            .frame(width: canvasSize.width, height: canvasSize.height)
            .overlay(alignment: .bottomLeading) {
                Text("拖动窗口 · 拖右下角调整")
                    .font(.system(size: 10, design: .monospaced))
                    .padding(4)
                    .background(paper.opacity(0.88))
                    .padding(5)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        model.beginWindowDrag(at: value.startLocation, canvasSize: canvasSize)
                        model.updateActiveWindowDrag(
                            translation: value.translation,
                            scaleX: scaleX,
                            scaleY: scaleY
                        )
                    }
                    .onEnded { _ in
                        model.endActiveWindowDrag()
                    }
            )
        }
        .aspectRatio(
            CGFloat(model.displayLayout.canvasWidth) / CGFloat(model.displayLayout.canvasHeight),
            contentMode: .fit
        )
        .clipped()
    }
}

struct DisplayWindowOverlay: View {
    @EnvironmentObject private var model: AppModel

    let window: DisplayWindow
    let canvasSize: CGSize

    var body: some View {
        let scaleX = canvasSize.width / CGFloat(model.displayLayout.canvasWidth)
        let scaleY = canvasSize.height / CGFloat(model.displayLayout.canvasHeight)
        let rect = CGRect(
            x: CGFloat(window.frame.x) * scaleX,
            y: CGFloat(window.frame.y) * scaleY,
            width: CGFloat(window.frame.width) * scaleX,
            height: CGFloat(window.frame.height) * scaleY
        )

        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())

            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(orange, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))

            HStack(spacing: 4) {
                Image(systemName: window.id.icon)
                Text(window.id.title)
                Text("· \(window.shape.title)")
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(paper)
                    .shadow(color: .black.opacity(0.18), radius: 2, x: 0, y: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(ink.opacity(0.2), lineWidth: 1)
            )
            .padding(4)

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(orange)
                        .frame(width: 19, height: 19)
                        .overlay {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(.white)
                        }
                        .contentShape(Rectangle())
                        // The parent preview gesture performs hit-testing for both move and resize.
                        // Keeping this handle visual-only prevents the two gestures from competing.
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: max(24, rect.width), height: max(24, rect.height))
        .position(x: rect.midX, y: rect.midY)
        .zIndex(Double(window.zIndex))
        .contentShape(Rectangle())
        .overlay {
            if model.selectedDisplayItem == window.id {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(ink.opacity(0.35), lineWidth: 1)
                    .padding(3)
                    .allowsHitTesting(false)
            }
        }
    }
}

struct SnapGuideView: View {
    @EnvironmentObject private var model: AppModel
    let guide: SnapGuide
    let canvasSize: CGSize

    var body: some View {
        let scaleX = canvasSize.width / CGFloat(model.displayLayout.canvasWidth)
        let scaleY = canvasSize.height / CGFloat(model.displayLayout.canvasHeight)

        if guide.type == .vertical {
            let xPos = CGFloat(guide.position) * scaleX
            Path { path in
                path.move(to: CGPoint(x: xPos, y: 0))
                path.addLine(to: CGPoint(x: xPos, y: canvasSize.height))
            }
            .stroke(Color(red: 1.0, green: 0.52, blue: 0.10), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            .shadow(color: Color.black.opacity(0.35), radius: 1, x: 0, y: 0)
            .allowsHitTesting(false)
        } else {
            let yPos = CGFloat(guide.position) * scaleY
            Path { path in
                path.move(to: CGPoint(x: 0, y: yPos))
                path.addLine(to: CGPoint(x: canvasSize.width, y: yPos))
            }
            .stroke(Color(red: 1.0, green: 0.52, blue: 0.10), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            .shadow(color: Color.black.opacity(0.35), radius: 1, x: 0, y: 0)
            .allowsHitTesting(false)
        }
    }
}

struct CodexSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var auth: CodexAppServerController

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Label("官方 Codex 授权", systemImage: "lock.shield")
                        .font(.title3.weight(.bold))
                    Text("应用直接调用官方 Codex app-server：它负责 ChatGPT OAuth/Passkey 登录、刷新本机授权状态，并通过 account/rateLimits/read 获取真实额度。应用不会读取浏览器 Cookie、密码或 auth.json。")
                        .foregroundStyle(.secondary)
                    HStack {
                        Circle().fill(model.isAuthorized ? Color.green : orange).frame(width: 9, height: 9)
                        Text(model.isAuthorized ? "已读取官方 Codex 用量" : "尚未授权")
                            .font(.system(size: 12, design: .monospaced))
                        Spacer()
                        Button("登录 / 刷新额度") { model.showCodexBrowser = true }
                            .buttonStyle(.borderedProminent)
                            .tint(orange)
                    }
                    if !auth.accountEmail.isEmpty {
                        Text("账号：\(auth.accountEmail)\(auth.planType.isEmpty ? "" : " · \(auth.planType)")")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section("当前数据显示") {
                LabeledContent("剩余", value: model.usage.displayRemaining)
                LabeledContent("已用", value: model.usage.displayUsed)
                LabeledContent("窗口", value: model.usage.windowSummary)
                LabeledContent("重置", value: model.usage.resetText)
                if let secondary = model.usage.secondaryRemainingPercent {
                    LabeledContent("次级窗口剩余", value: "\(secondary)%")
                }
                if let plan = model.usage.planType, !plan.isEmpty {
                    LabeledContent("套餐", value: plan)
                }
                LabeledContent("来源", value: model.usage.source)
                LabeledContent("读取时间", value: model.usage.capturedAt.formatted(date: .abbreviated, time: .shortened))
            }

            Section {
                Text("说明：OpenAI 的 Codex 额度由官方限额窗口返回，可能同时包含 5 小时和周窗口。每次自动刷新会重新请求官方额度；如果本机没有 ChatGPT/Codex 可执行文件，请先安装官方 ChatGPT 桌面版或 Codex CLI。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(paper)
        .padding(28)
        .navigationTitle("Codex 授权")
    }
}

struct WeatherSettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("位置") {
                TextField("城市或地址", text: $model.weatherQuery)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Text("默认位置：北京")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(model.isWeatherLoading ? "查询中…" : "查询天气") {
                        loadWeather()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(orange)
                    .disabled(model.isWeatherLoading)
                }
            }
            Section("当前天气") {
                LabeledContent("地点", value: model.weather.locationName)
                LabeledContent("温度", value: model.weather.temperatureText)
                LabeledContent("状况", value: model.weather.condition)
                LabeledContent("今日", value: model.weather.rangeText)
            }
            Section {
                Text("天气使用 Open-Meteo 的地理编码与预报接口，不需要额外 API Key。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(paper)
        .padding(28)
        .navigationTitle("天气位置")
    }

    private func loadWeather() {
        model.isWeatherLoading = true
        let query = model.weatherQuery
        Task {
            do {
                model.setWeather(try await WeatherService.shared.fetch(query: query))
                model.persistSettings()
            } catch {
                model.lastError = error.localizedDescription
            }
            model.isWeatherLoading = false
        }
    }
}

struct HomeAssistantSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var baseURL: String = ""
    @State private var token: String = ""
    @State private var isTesting = false
    @State private var testResult: String?
    @State private var isSuccess: Bool = false
    @State private var selectedTempID: String = ""
    @State private var selectedHumID: String = ""

    var body: some View {
        Form {
            Section("Home Assistant 实例连接") {
                TextField("实例地址 (如 http://192.168.1.100:8123 或 http://homeassistant.local:8123)", text: $baseURL)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))

                SecureField("长期访问令牌 (Long-Lived Access Token)", text: $token)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))

                HStack {
                    Text("在 Home Assistant 中点击左下角用户头像 -> 安全 -> 长期访问令牌 创建。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(isTesting ? "连接中…" : "测试并读取实体") {
                        testAndFetch()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(orange)
                    .disabled(isTesting || baseURL.isEmpty)
                }

                if let testResult = testResult {
                    Text(testResult)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(isSuccess ? .green : orange)
                }
            }

            Section("传感器绑定") {
                if model.haAvailableEntities.isEmpty {
                    Text("尚未读取实体列表。连接成功后可在此直接选择温湿度传感器；未选择时自动匹配。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Picker("室内温度传感器", selection: $selectedTempID) {
                        Text("自动识别 / 默认").tag("")
                        ForEach(temperatureEntities) { entity in
                            Text("\(entity.name) (\(entity.displayState))").tag(entity.id)
                        }
                    }
                    .onChange(of: selectedTempID) { newValue in
                        var nextConfig = model.haConfig
                        nextConfig.temperatureEntityID = newValue
                        model.setHomeAssistantConfig(nextConfig)
                    }

                    Picker("相对湿度传感器", selection: $selectedHumID) {
                        Text("自动识别 / 默认").tag("")
                        ForEach(humidityEntities) { entity in
                            Text("\(entity.name) (\(entity.displayState))").tag(entity.id)
                        }
                    }
                    .onChange(of: selectedHumID) { newValue in
                        var nextConfig = model.haConfig
                        nextConfig.humidityEntityID = newValue
                        model.setHomeAssistantConfig(nextConfig)
                    }
                }
            }

            Section("当前家庭状态概览") {
                LabeledContent("连接状态", value: model.haSnapshot.isConfigured ? (model.haSnapshot.isOnline ? "在线" : "离线") : "演示数据 (未配置)")
                LabeledContent(model.haSnapshot.temperatureName, value: model.haSnapshot.temperatureText)
                LabeledContent(model.haSnapshot.humidityName, value: model.haSnapshot.humidityText)
                LabeledContent("照明设备", value: model.haSnapshot.lightsSummary)
                ForEach(model.haSnapshot.items) { item in
                    LabeledContent(item.name, value: item.state)
                }
            }

            Section {
                Button {
                    model.refreshHomeAssistant()
                } label: {
                    Label("立即刷新数据", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
                .tint(orange)
                .disabled(model.isHALoading)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(paper)
        .padding(28)
        .navigationTitle("家庭看板")
        .onAppear {
            baseURL = model.haConfig.baseURL
            token = model.haConfig.token
            selectedTempID = model.haConfig.temperatureEntityID
            selectedHumID = model.haConfig.humidityEntityID
        }
    }

    private var temperatureEntities: [HAEntityItem] {
        let list = model.haAvailableEntities.filter { entity in
            let idLower = entity.id.lowercased()
            let nameLower = entity.name.lowercased()
            let unit = entity.unit?.lowercased() ?? ""
            let devClass = entity.deviceClass?.lowercased() ?? ""
            return entity.id.hasPrefix("sensor.") && (
                devClass == "temperature" ||
                unit.contains("°c") || unit.contains("℃") || unit.contains("°f") || unit.contains("°") || unit == "c" ||
                idLower.contains("temp") || idLower.contains("temperature") || idLower.contains("wendu") || idLower.contains("wen_du") ||
                nameLower.contains("温度") || nameLower.contains("气温")
            )
        }
        return list.isEmpty ? model.haAvailableEntities.filter { $0.id.hasPrefix("sensor.") } : list
    }

    private var humidityEntities: [HAEntityItem] {
        let list = model.haAvailableEntities.filter { entity in
            let idLower = entity.id.lowercased()
            let nameLower = entity.name.lowercased()
            let unit = entity.unit?.lowercased() ?? ""
            let devClass = entity.deviceClass?.lowercased() ?? ""
            return entity.id.hasPrefix("sensor.") && (
                devClass == "humidity" ||
                unit == "%" ||
                idLower.contains("hum") || idLower.contains("humidity") || idLower.contains("shidu") || idLower.contains("shi_du") ||
                nameLower.contains("湿度")
            )
        }
        return list.isEmpty ? model.haAvailableEntities.filter { $0.id.hasPrefix("sensor.") } : list
    }

    private func testAndFetch() {
        isTesting = true
        testResult = nil
        Task {
            let (success, msg) = await model.testHomeAssistantConnection(url: baseURL, token: token)
            if success {
                var config = model.haConfig
                config.baseURL = baseURL
                config.token = token
                let entities = await model.fetchHomeAssistantEntities(url: baseURL, token: token)
                model.setHomeAssistantConfig(config)
                await MainActor.run {
                    self.isSuccess = true
                    self.testResult = "连接成功！已获取 \(entities.count) 个实体。"
                    self.isTesting = false
                }
            } else {
                await MainActor.run {
                    self.isSuccess = false
                    self.testResult = "连接失败：\(msg)"
                    self.isTesting = false
                }
            }
        }
    }
}

struct DeviceSettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("二维码配对") {
                HStack(spacing: 10) {
                    Button {
                        model.showQRCodeScanner = true
                        model.pairingScanMessage = nil
                    } label: {
                        Label("摄像头扫码", systemImage: "qrcode.viewfinder")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(orange)

                    Button("从图片识别") {
                        importQRCodeImage()
                    }
                    .buttonStyle(.bordered)
                }
                Text("使用 Mac 摄像头扫描设备上的 AirPage 二维码，自动读取 16 位设备 ID 和 X3 / X4 型号。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let pairingScanMessage = model.pairingScanMessage {
                    Text(pairingScanMessage)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(pairingScanMessage.hasPrefix("已识别") ? .secondary : orange)
                }
            }

            Section("AirPage 配对") {
                TextField("16 位设备 ID", text: $model.deviceID)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .onChange(of: model.deviceID) { newValue in
                        model.deviceID = String(newValue.filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(16))
                        model.persistSettings()
                    }
                Picker("设备型号", selection: $model.deviceModel) {
                    Text("xteink x3 · 528×792").tag("xteink-x3")
                    Text("xteink x4 · 480×800").tag("xteink-x4")
                }
                .onChange(of: model.deviceModel) { _ in model.persistSettings(); model.rebuildPreview() }
                HStack {
                    Text(model.deviceIDIsValid ? "ID 格式正确" : "请输入 AirPage 页面显示的 16 位 ID")
                        .font(.footnote)
                        .foregroundStyle(model.deviceIDIsValid ? .green : .secondary)
                    Spacer()
                    Button("打开 AirPage") {
                        AirPageService.shared.openPairingPage(config: model.deviceConfig)
                    }
                    .disabled(!model.deviceIDIsValid)
                }
            }

            Section("服务地址（高级）") {
                TextField("AirPage 地址", text: $model.airPageBaseURL)
                    .onChange(of: model.airPageBaseURL) { _ in model.persistSettings() }
                TextField("MQTT WebSocket 地址", text: $model.mqttWebSocketURL)
                    .font(.system(.body, design: .monospaced))
                    .onChange(of: model.mqttWebSocketURL) { _ in model.persistSettings() }
                Text("默认使用中文 AirPage：airpage.yunhug.com；MQTT 仅发送刷新通知，图片通过 HTTPS 上传。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button {
                    model.performUpdate(manual: true)
                } label: {
                    Label("测试上传并推送", systemImage: "paperplane")
                }
                .buttonStyle(.borderedProminent)
                .tint(orange)
                .disabled(!model.deviceIDIsValid || model.isSending)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(paper)
        .padding(28)
        .navigationTitle("设备配对")
        .sheet(isPresented: $model.showQRCodeScanner) {
            QRCodeScannerSheet(model: model) { payload in
                applyQRCodePayload(payload)
            }
        }
    }

    private func applyQRCodePayload(_ payload: String) {
        guard let pairing = DevicePairingQRParser.parse(payload) else {
            model.pairingScanMessage = "二维码已读取，但没有找到有效的 16 位设备 ID"
            return
        }

        model.deviceID = pairing.id
        if let modelID = pairing.model {
            model.deviceModel = modelID
        }
        model.persistSettings()
        model.rebuildPreview()

        if let modelID = pairing.model {
            model.pairingScanMessage = "已识别设备：\(pairing.id) · \(modelID.uppercased())"
        } else {
            model.pairingScanMessage = "已识别设备：\(pairing.id) · 型号保持当前选择"
        }
    }

    private func importQRCodeImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let payload = try QRCodeImageDecoder.decode(from: url)
            applyQRCodePayload(payload)
        } catch {
            model.pairingScanMessage = "图片识别失败：\(error.localizedDescription)"
        }
    }
}

struct InfoCard<Content: View>: View {
    let title: String
    let icon: String
    let content: () -> Content

    init(title: String, icon: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .black, design: .monospaced))
            content()
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(paper).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ink.opacity(0.14), lineWidth: 1)))
    }
}

struct PixelMark: View {
    var body: some View {
        Canvas { context, size in
            let block = size.width / 7
            let cells = [
                (2, 0), (3, 0), (1, 1), (2, 1), (3, 1), (4, 1),
                (0, 2), (1, 2), (2, 2), (3, 2), (4, 2), (5, 2),
                (0, 3), (1, 3), (2, 3), (3, 3), (4, 3), (5, 3),
                (1, 4), (2, 4), (3, 4), (4, 4), (5, 4),
                (2, 5), (3, 5), (4, 5)
            ]
            for (x, y) in cells {
                context.fill(Path(CGRect(x: CGFloat(x) * block, y: CGFloat(y) * block, width: block, height: block)), with: .foreground)
            }
        }
        .foregroundStyle(ink)
    }
}

struct CodexAuthorizationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var controller: CodexAppServerController
    let onRead: (Result<UsageSnapshot, Error>) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Codex 官方授权")
                        .font(.headline)
                    Text(controller.lastMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("官方浏览器登录") {
                    controller.startLogin { result in
                        onRead(result)
                        if case .success = result { dismiss() }
                    }
                }
                    .buttonStyle(.borderedProminent)
                    .tint(orange)
                    .disabled(controller.isLoading)
                Button(controller.isLoading ? "读取中…" : "刷新官方额度") {
                    controller.refreshUsage { result in
                        onRead(result)
                    }
                }
                .disabled(controller.isLoading)
                Button("完成") { dismiss() }
            }
            .padding(14)
            Divider()

            VStack(alignment: .leading, spacing: 14) {
                Text("官方 Codex app-server")
                    .font(.headline)
                Text("点击“官方浏览器登录”后，Codex 会生成一次性授权地址并交给 Safari/Chrome。登录完成后，本机官方 Codex 会保存并刷新授权状态，应用再读取 account/rateLimits/read 的额度窗口。")
                    .foregroundStyle(.secondary)
                if !controller.accountEmail.isEmpty {
                    HStack {
                        Text("账号")
                        Spacer()
                        Text(controller.accountEmail)
                            .font(.system(.body, design: .monospaced))
                    }
                }
                if !controller.planType.isEmpty {
                    HStack {
                        Text("套餐")
                        Spacer()
                        Text(controller.planType)
                            .font(.system(.body, design: .monospaced))
                    }
                }
                if !controller.executablePath.isEmpty {
                    Text("来源：\(controller.executablePath)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                } else {
                    Text("来源：等待连接本机官方 Codex")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
            Spacer(minLength: 0)
        }
        .frame(minWidth: 760, minHeight: 420)
        .onAppear {
            controller.refreshUsage { result in
                if case .success = result { onRead(result) }
            }
        }
    }
}
