import AppKit
import Combine
import Foundation

enum AppSection: String, CaseIterable, Identifiable {
    case dashboard
    case codex
    case weather
    case homeAssistant
    case device

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "显示板"
        case .codex: return "Codex 授权"
        case .weather: return "天气位置"
        case .homeAssistant: return "家庭看板"
        case .device: return "设备配对"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: return "rectangle.on.rectangle"
        case .codex: return "chevron.left.forwardslash.chevron.right"
        case .weather: return "cloud.sun"
        case .homeAssistant: return "house"
        case .device: return "dot.radiowaves.left.and.right"
        }
    }
}

enum DisplayItem: String, CaseIterable, Codable, Hashable, Identifiable {
    case codex
    case weather
    case homeAssistant
    case todo
    case week

    var id: String { rawValue }

    var title: String {
        switch self {
        case .codex: return "CodexBoard"
        case .weather: return "天气"
        case .homeAssistant: return "家庭看板"
        case .todo: return "待办事项"
        case .week: return "周历"
        }
    }

    var icon: String {
        switch self {
        case .codex: return "chevron.left.forwardslash.chevron.right"
        case .weather: return "cloud.sun"
        case .homeAssistant: return "house.fill"
        case .todo: return "checklist"
        case .week: return "calendar"
        }
    }
}

enum HADeviceIconType: String, Codable {
    case light
    case switchToggle
    case climate
    case door
    case power
    case sensor
}

struct HADeviceStatusItem: Codable, Identifiable, Equatable {
    var id: String { name }
    let name: String
    let state: String
    let iconType: HADeviceIconType
}

struct HAEntityItem: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let state: String
    let unit: String?
    var deviceClass: String? = nil

    var displayState: String {
        if let unit = unit, !unit.isEmpty {
            return "\(state) \(unit)"
        }
        return state
    }
}

struct HomeAssistantConfig: Codable, Equatable {
    var baseURL: String = "http://homeassistant.local:8123"
    var token: String = ""
    var temperatureEntityID: String = ""
    var humidityEntityID: String = ""
    var monitoredEntityIDs: [String] = []

    static let `default` = HomeAssistantConfig()
}

struct HomeAssistantSnapshot: Codable, Equatable {
    var temperature: Double?
    var temperatureName: String
    var humidity: Double?
    var humidityName: String
    var lightsOnCount: Int
    var totalLightsCount: Int
    var items: [HADeviceStatusItem]
    var isOnline: Bool
    var isConfigured: Bool
    var fetchedAt: Date

    var temperatureText: String {
        guard let temperature = temperature else { return "--.-°C" }
        return String(format: "%.1f°C", temperature)
    }

    var humidityText: String {
        guard let humidity = humidity else { return "--%" }
        return "\(Int(round(humidity)))%"
    }

    var lightsSummary: String {
        "\(lightsOnCount) / \(totalLightsCount) 开启"
    }

    static func mock(isConfigured: Bool = false) -> HomeAssistantSnapshot {
        HomeAssistantSnapshot(
            temperature: 23.8,
            temperatureName: "客厅温度",
            humidity: 55.0,
            humidityName: "室内湿度",
            lightsOnCount: 3,
            totalLightsCount: 8,
            items: [
                HADeviceStatusItem(name: "客厅空调", state: "制冷 24°C", iconType: .climate),
                HADeviceStatusItem(name: "全屋功耗", state: "320 W", iconType: .power),
                HADeviceStatusItem(name: "大门门锁", state: "已上锁", iconType: .door)
            ],
            isOnline: true,
            isConfigured: isConfigured,
            fetchedAt: .now
        )
    }
}

enum DisplayShape: String, CaseIterable, Codable, Hashable, Identifiable {
    case rectangle
    case square

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rectangle: return "矩形"
        case .square: return "方形"
        }
    }
}

enum DisplayOrientation: String, Codable, Hashable, Identifiable, CaseIterable {
    case portrait
    case landscape

    var id: String { rawValue }

    var title: String {
        switch self {
        case .portrait: return "竖屏"
        case .landscape: return "横屏"
        }
    }

    var systemImage: String {
        switch self {
        case .portrait: return "rectangle.portrait"
        case .landscape: return "rectangle.landscape"
        }
    }

    var canvasWidth: Int {
        switch self {
        case .portrait: return 528
        case .landscape: return 792
        }
    }

    var canvasHeight: Int {
        switch self {
        case .portrait: return 792
        case .landscape: return 528
        }
    }

    var sizeText: String { "\(canvasWidth)×\(canvasHeight)" }
}

enum DisplayPalette: String, Codable, Hashable, Identifiable, CaseIterable {
    case blackOnWhite
    case whiteOnBlack

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blackOnWhite: return "白底黑字"
        case .whiteOnBlack: return "黑底白字"
        }
    }

    var systemImage: String {
        switch self {
        case .blackOnWhite: return "circle.lefthalf.filled"
        case .whiteOnBlack: return "circle.righthalf.filled"
        }
    }
}

struct DisplayFrame: Codable, Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    func clamped(
        canvasWidth: Double = 528,
        canvasHeight: Double = 792,
        minWidth: Double = 160,
        minHeight: Double = 100,
        margin: Double = 8
    ) -> DisplayFrame {
        var result = self
        result.width = min(max(result.width, minWidth), canvasWidth - margin * 2)
        result.height = min(max(result.height, minHeight), canvasHeight - margin * 2)
        result.x = min(max(result.x, margin), canvasWidth - margin - result.width)
        result.y = min(max(result.y, 48), canvasHeight - margin - result.height)
        return result
    }
}

struct DisplayWindow: Codable, Equatable, Identifiable {
    let id: DisplayItem
    var isVisible: Bool
    var shape: DisplayShape
    var frame: DisplayFrame
    var zIndex: Int

    init(
        id: DisplayItem,
        isVisible: Bool,
        shape: DisplayShape,
        frame: DisplayFrame,
        zIndex: Int = 0
    ) {
        self.id = id
        self.isVisible = isVisible
        self.shape = shape
        self.frame = frame
        self.zIndex = zIndex
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case isVisible
        case shape
        case frame
        case zIndex
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(DisplayItem.self, forKey: .id)
        isVisible = try container.decode(Bool.self, forKey: .isVisible)
        shape = try container.decode(DisplayShape.self, forKey: .shape)
        frame = try container.decode(DisplayFrame.self, forKey: .frame)
        zIndex = try container.decodeIfPresent(Int.self, forKey: .zIndex) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(isVisible, forKey: .isVisible)
        try container.encode(shape, forKey: .shape)
        try container.encode(frame, forKey: .frame)
        try container.encode(zIndex, forKey: .zIndex)
    }
}

struct DisplayLayout: Codable, Equatable {
    var orientation: DisplayOrientation
    var palette: DisplayPalette
    var windows: [DisplayWindow]

    init(
        orientation: DisplayOrientation = .portrait,
        palette: DisplayPalette = .blackOnWhite,
        windows: [DisplayWindow]
    ) {
        self.orientation = orientation
        self.palette = palette
        self.windows = windows
    }

    private enum CodingKeys: String, CodingKey {
        case orientation
        case palette
        case windows
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Older saved layouts did not have an orientation field.
        orientation = try container.decodeIfPresent(DisplayOrientation.self, forKey: .orientation) ?? .portrait
        // Older saved layouts were always white paper with black ink.
        palette = try container.decodeIfPresent(DisplayPalette.self, forKey: .palette) ?? .blackOnWhite
        windows = try container.decode([DisplayWindow].self, forKey: .windows)
    }

    var canvasWidth: Int { orientation.canvasWidth }
    var canvasHeight: Int { orientation.canvasHeight }

    static let `default` = DisplayLayout(windows: [
        DisplayWindow(
            id: .codex,
            isVisible: true,
            shape: .rectangle,
            frame: DisplayFrame(x: 24, y: 52, width: 480, height: 215),
            zIndex: 0
        ),
        DisplayWindow(
            id: .weather,
            isVisible: true,
            shape: .rectangle,
            frame: DisplayFrame(x: 24, y: 541, width: 480, height: 160),
            zIndex: 1
        ),
        DisplayWindow(
            id: .homeAssistant,
            isVisible: false,
            shape: .rectangle,
            frame: DisplayFrame(x: 24, y: 541, width: 480, height: 160),
            zIndex: 2
        ),
        DisplayWindow(
            id: .todo,
            isVisible: false,
            shape: .rectangle,
            frame: DisplayFrame(x: 24, y: 279, width: 234, height: 250),
            zIndex: 3
        ),
        DisplayWindow(
            id: .week,
            isVisible: false,
            shape: .rectangle,
            frame: DisplayFrame(x: 270, y: 279, width: 234, height: 250),
            zIndex: 4
        )
    ])

    var visibleWindows: [DisplayWindow] {
        windows
            .filter(\.isVisible)
            .sorted { lhs, rhs in
                if lhs.zIndex == rhs.zIndex { return lhs.id.rawValue < rhs.id.rawValue }
                return lhs.zIndex < rhs.zIndex
            }
    }

    func window(for item: DisplayItem) -> DisplayWindow {
        windows.first(where: { $0.id == item }) ?? DisplayWindow(
            id: item,
            isVisible: false,
            shape: .rectangle,
            frame: defaultFrame(for: item),
            zIndex: (windows.map(\.zIndex).max() ?? -1) + 1
        )
    }

    mutating func ensureAllItems() {
        for item in DisplayItem.allCases where !windows.contains(where: { $0.id == item }) {
            windows.append(DisplayWindow(
                id: item,
                isVisible: false,
                shape: .rectangle,
                frame: defaultFrame(for: item),
                zIndex: (windows.map(\.zIndex).max() ?? -1) + 1
            ))
        }
        normalizeLayerOrder()
    }

    mutating func setOrientation(_ nextOrientation: DisplayOrientation) {
        guard orientation != nextOrientation else { return }
        let previousOrientation = orientation
        orientation = nextOrientation

        // Rotate existing top-left-origin frames so a hand-tuned layout keeps
        // its relative positions when the canvas changes aspect ratio.
        for index in windows.indices {
            let current = windows[index].frame
            let rotated = DisplayFrame(
                x: Double(previousOrientation.canvasHeight) - current.y - current.height,
                y: current.x,
                width: current.height,
                height: current.width
            )
            let minimum = minimumSize(for: windows[index].id)
            windows[index].frame = rotated.clamped(
                canvasWidth: Double(canvasWidth),
                canvasHeight: Double(canvasHeight),
                minWidth: minimum.width,
                minHeight: minimum.height
            )
        }
    }

    mutating func setVisible(_ visible: Bool, for item: DisplayItem) {
        if let index = windows.firstIndex(where: { $0.id == item }) {
            windows[index].isVisible = visible
        } else {
            windows.append(DisplayWindow(
                id: item,
                isVisible: visible,
                shape: .rectangle,
                frame: defaultFrame(for: item),
                zIndex: (windows.map(\.zIndex).max() ?? -1) + 1
            ))
        }
    }

    mutating func setShape(_ shape: DisplayShape, for item: DisplayItem) {
        guard let index = windows.firstIndex(where: { $0.id == item }) else { return }
        windows[index].shape = shape
        let current = windows[index].frame
        if shape == .square {
            let minimum = minimumSize(for: item)
            let side = max(min(current.width, current.height), max(minimum.width, minimum.height))
            windows[index].frame = DisplayFrame(
                x: current.x,
                y: current.y,
                width: side,
                height: side
            )
        } else {
            let preset = defaultFrame(for: item)
            windows[index].frame = DisplayFrame(
                x: current.x,
                y: current.y,
                width: preset.width,
                height: preset.height
            )
        }
        windows[index].frame = windows[index].frame.clamped(
            canvasWidth: Double(canvasWidth),
            canvasHeight: Double(canvasHeight),
            minWidth: minimumSize(for: item).width,
            minHeight: minimumSize(for: item).height
        )
    }

    mutating func setFrame(_ frame: DisplayFrame, for item: DisplayItem) {
        guard let index = windows.firstIndex(where: { $0.id == item }) else { return }
        let minimum = minimumSize(for: item)
        windows[index].frame = frame.clamped(
            canvasWidth: Double(canvasWidth),
            canvasHeight: Double(canvasHeight),
            minWidth: minimum.width,
            minHeight: minimum.height
        )
    }

    mutating func moveLayer(_ item: DisplayItem, towardFront: Bool) {
        let ordered = windows.sorted {
            if $0.zIndex == $1.zIndex { return $0.id.rawValue < $1.id.rawValue }
            return $0.zIndex < $1.zIndex
        }
        guard let currentIndex = ordered.firstIndex(where: { $0.id == item }) else { return }
        let targetIndex = towardFront ? currentIndex + 1 : currentIndex - 1
        guard ordered.indices.contains(targetIndex) else { return }
        let current = ordered[currentIndex]
        let target = ordered[targetIndex]
        guard let currentWindowIndex = windows.firstIndex(where: { $0.id == current.id }),
              let targetWindowIndex = windows.firstIndex(where: { $0.id == target.id }) else { return }
        windows[currentWindowIndex].zIndex = target.zIndex
        windows[targetWindowIndex].zIndex = current.zIndex
    }

    private mutating func normalizeLayerOrder() {
        let orderedIDs = windows
            .enumerated()
            .sorted { lhs, rhs in
                if lhs.element.zIndex == rhs.element.zIndex { return lhs.offset < rhs.offset }
                return lhs.element.zIndex < rhs.element.zIndex
            }
            .map(\.element.id)
        for (rank, id) in orderedIDs.enumerated() {
            if let index = windows.firstIndex(where: { $0.id == id }) {
                windows[index].zIndex = rank
            }
        }
    }

    mutating func autoArrangeVisible() {
        if orientation == .landscape {
            autoArrangeLandscapeVisible()
            return
        }
        let visible = Set(windows.filter(\.isVisible).map(\.id))
        if visible == Set([.codex, .weather, .homeAssistant, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 194), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 274, width: 234, height: 230), for: .todo)
            setDefaultFrame(DisplayFrame(x: 270, y: 274, width: 234, height: 230), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 518, width: 234, height: 250), for: .homeAssistant)
            setDefaultFrame(DisplayFrame(x: 270, y: 518, width: 234, height: 250), for: .weather)
        } else if visible == Set([.codex, .weather, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 210), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 290, width: 234, height: 240), for: .todo)
            setDefaultFrame(DisplayFrame(x: 270, y: 290, width: 234, height: 240), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 544, width: 480, height: 224), for: .weather)
        } else if visible == Set([.codex, .weather, .homeAssistant, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 210), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 290, width: 480, height: 224), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 528, width: 234, height: 240), for: .homeAssistant)
            setDefaultFrame(DisplayFrame(x: 270, y: 528, width: 234, height: 240), for: .weather)
        } else if visible == Set([.codex, .weather, .homeAssistant, .todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 210), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 290, width: 480, height: 224), for: .todo)
            setDefaultFrame(DisplayFrame(x: 24, y: 528, width: 234, height: 240), for: .homeAssistant)
            setDefaultFrame(DisplayFrame(x: 270, y: 528, width: 234, height: 240), for: .weather)
        } else if visible == Set([.codex, .weather, .homeAssistant]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 224), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 304, width: 480, height: 224), for: .homeAssistant)
            setDefaultFrame(DisplayFrame(x: 24, y: 542, width: 480, height: 226), for: .weather)
        } else if visible == Set([.codex, .weather, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 224), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 304, width: 480, height: 224), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 542, width: 480, height: 226), for: .weather)
        } else if visible == Set([.codex, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 240), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 320, width: 234, height: 448), for: .todo)
            setDefaultFrame(DisplayFrame(x: 270, y: 320, width: 234, height: 448), for: .week)
        } else if visible == Set([.weather, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 234, height: 448), for: .todo)
            setDefaultFrame(DisplayFrame(x: 270, y: 66, width: 234, height: 448), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 528, width: 480, height: 240), for: .weather)
        } else if visible == Set([.codex, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 344), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 424, width: 480, height: 344), for: .week)
        } else if visible == Set([.weather, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 344), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 424, width: 480, height: 344), for: .weather)
        } else if visible == Set([.todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 234, height: 702), for: .todo)
            setDefaultFrame(DisplayFrame(x: 270, y: 66, width: 234, height: 702), for: .week)
        } else if visible == Set([.codex, .weather, .todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 240), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 320, width: 234, height: 448), for: .todo)
            setDefaultFrame(DisplayFrame(x: 270, y: 320, width: 234, height: 448), for: .weather)
        } else if visible == Set([.codex, .homeAssistant]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 344), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 424, width: 480, height: 344), for: .homeAssistant)
        } else if visible == Set([.homeAssistant, .weather]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 344), for: .homeAssistant)
            setDefaultFrame(DisplayFrame(x: 24, y: 424, width: 480, height: 344), for: .weather)
        } else if visible == Set([.homeAssistant]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 702), for: .homeAssistant)
        } else if visible == Set([.codex, .weather]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 344), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 424, width: 480, height: 344), for: .weather)
        } else if visible == Set([.codex, .todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 344), for: .codex)
            setDefaultFrame(DisplayFrame(x: 24, y: 424, width: 480, height: 344), for: .todo)
        } else if visible == Set([.weather, .todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 344), for: .todo)
            setDefaultFrame(DisplayFrame(x: 24, y: 424, width: 480, height: 344), for: .weather)
        } else if visible == Set([.codex]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 702), for: .codex)
        } else if visible == Set([.weather]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 702), for: .weather)
        } else if visible == Set([.todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 702), for: .todo)
        } else if visible == Set([.week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 702), for: .week)
        } else {
            // General grid fallback
            let items = windows.filter(\.isVisible).map(\.id)
            let count = items.count
            if count == 1, let first = items.first {
                setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 702), for: first)
            } else if count == 2 {
                setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 480, height: 344), for: items[0])
                setDefaultFrame(DisplayFrame(x: 24, y: 424, width: 480, height: 344), for: items[1])
            } else if count >= 3 {
                let availableH = 702.0 - Double(count - 1) * 14.0
                let h = max(110.0, availableH / Double(count))
                for (i, id) in items.enumerated() {
                    setDefaultFrame(DisplayFrame(x: 24, y: 66 + Double(i) * (h + 14), width: 480, height: h), for: id)
                }
            }
        }
    }

    private mutating func autoArrangeLandscapeVisible() {
        let visible = Set(windows.filter(\.isVisible).map(\.id))
        if visible == Set([.codex, .weather, .homeAssistant, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 240, height: 212), for: .codex)
            setDefaultFrame(DisplayFrame(x: 276, y: 66, width: 240, height: 212), for: .todo)
            setDefaultFrame(DisplayFrame(x: 528, y: 66, width: 240, height: 212), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 292, width: 366, height: 212), for: .homeAssistant)
            setDefaultFrame(DisplayFrame(x: 402, y: 292, width: 366, height: 212), for: .weather)
        } else if visible == Set([.codex, .weather, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 240, height: 212), for: .codex)
            setDefaultFrame(DisplayFrame(x: 276, y: 66, width: 240, height: 212), for: .todo)
            setDefaultFrame(DisplayFrame(x: 528, y: 66, width: 240, height: 212), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 292, width: 744, height: 212), for: .weather)
        } else if visible == Set([.codex, .weather, .homeAssistant]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 212), for: .codex)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 212), for: .homeAssistant)
            setDefaultFrame(DisplayFrame(x: 24, y: 292, width: 744, height: 212), for: .weather)
        } else if visible == Set([.codex, .weather, .todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 212), for: .codex)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 212), for: .weather)
            setDefaultFrame(DisplayFrame(x: 24, y: 292, width: 744, height: 212), for: .todo)
        } else if visible == Set([.codex, .weather, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 212), for: .codex)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 212), for: .week)
            setDefaultFrame(DisplayFrame(x: 24, y: 292, width: 744, height: 212), for: .weather)
        } else if visible == Set([.codex, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 240, height: 438), for: .codex)
            setDefaultFrame(DisplayFrame(x: 276, y: 66, width: 240, height: 438), for: .todo)
            setDefaultFrame(DisplayFrame(x: 528, y: 66, width: 240, height: 438), for: .week)
        } else if visible == Set([.weather, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 240, height: 438), for: .todo)
            setDefaultFrame(DisplayFrame(x: 276, y: 66, width: 240, height: 438), for: .week)
            setDefaultFrame(DisplayFrame(x: 528, y: 66, width: 240, height: 438), for: .weather)
        } else if visible == Set([.codex, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: .codex)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: .week)
        } else if visible == Set([.weather, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: .week)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: .weather)
        } else if visible == Set([.todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: .todo)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: .week)
        } else if visible == Set([.codex, .homeAssistant]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: .codex)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: .homeAssistant)
        } else if visible == Set([.homeAssistant, .weather]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: .homeAssistant)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: .weather)
        } else if visible == Set([.homeAssistant]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 744, height: 438), for: .homeAssistant)
        } else if visible == Set([.codex, .weather]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: .codex)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: .weather)
        } else if visible == Set([.codex, .todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: .codex)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: .todo)
        } else if visible == Set([.weather, .todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: .todo)
            setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: .weather)
        } else if visible == Set([.codex]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 744, height: 438), for: .codex)
        } else if visible == Set([.weather]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 744, height: 438), for: .weather)
        } else if visible == Set([.todo]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 744, height: 438), for: .todo)
        } else if visible == Set([.week]) {
            setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 744, height: 438), for: .week)
        } else {
            let items = windows.filter(\.isVisible).map(\.id)
            let count = items.count
            if count == 1, let first = items.first {
                setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 744, height: 438), for: first)
            } else if count == 2 {
                setDefaultFrame(DisplayFrame(x: 24, y: 66, width: 366, height: 438), for: items[0])
                setDefaultFrame(DisplayFrame(x: 402, y: 66, width: 366, height: 438), for: items[1])
            } else if count >= 3 {
                let availableW = 744.0 - Double(count - 1) * 12.0
                let w = max(180.0, availableW / Double(count))
                for (i, id) in items.enumerated() {
                    setDefaultFrame(DisplayFrame(x: 24 + Double(i) * (w + 12), y: 66, width: w, height: 438), for: id)
                }
            }
        }
    }

    private func defaultFrame(for item: DisplayItem) -> DisplayFrame {
        if orientation == .landscape {
            switch item {
            case .codex: return DisplayFrame(x: 24, y: 66, width: 240, height: 212)
            case .weather: return DisplayFrame(x: 24, y: 292, width: 744, height: 212)
            case .homeAssistant: return DisplayFrame(x: 24, y: 292, width: 744, height: 212)
            case .todo: return DisplayFrame(x: 276, y: 66, width: 240, height: 212)
            case .week: return DisplayFrame(x: 528, y: 66, width: 240, height: 212)
            }
        }
        switch item {
        case .codex: return DisplayFrame(x: 24, y: 66, width: 480, height: 210)
        case .weather: return DisplayFrame(x: 24, y: 544, width: 480, height: 224)
        case .homeAssistant: return DisplayFrame(x: 24, y: 544, width: 480, height: 224)
        case .todo: return DisplayFrame(x: 24, y: 290, width: 234, height: 240)
        case .week: return DisplayFrame(x: 270, y: 290, width: 234, height: 240)
        }
    }

    func minimumSize(for item: DisplayItem) -> (width: Double, height: Double) {
        switch item {
        case .codex: return (220, 160)
        case .weather: return (220, 160)
        case .homeAssistant: return (220, 160)
        case .todo: return (220, 160)
        case .week: return (220, 160)
        }
    }

    private mutating func setDefaultFrame(_ frame: DisplayFrame, for item: DisplayItem, shape: DisplayShape = .rectangle) {
        guard let index = windows.firstIndex(where: { $0.id == item }) else { return }
        windows[index].shape = shape
        windows[index].frame = frame.clamped(
            canvasWidth: Double(canvasWidth),
            canvasHeight: Double(canvasHeight),
            minWidth: minimumSize(for: item).width,
            minHeight: minimumSize(for: item).height
        )
    }
}

struct DisplayPreset: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var layout: DisplayLayout
    var todoText: String
    var displayLogo: String
    var displayMenuText: String
    var showPet: Bool

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case layout
        case todoText
        case displayLogo
        case displayMenuText
        case showPet
        case showTrash // Legacy key from versions before the pet frame feature.
    }

    init(
        id: String = UUID().uuidString,
        name: String,
        layout: DisplayLayout,
        todoText: String,
        displayLogo: String,
        displayMenuText: String,
        showPet: Bool
    ) {
        self.id = id
        self.name = name
        self.layout = layout
        self.todoText = todoText
        self.displayLogo = displayLogo
        self.displayMenuText = displayMenuText
        self.showPet = showPet
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        layout = try container.decode(DisplayLayout.self, forKey: .layout)
        todoText = try container.decode(String.self, forKey: .todoText)
        displayLogo = try container.decode(String.self, forKey: .displayLogo)
        displayMenuText = try container.decode(String.self, forKey: .displayMenuText)
        showPet = try container.decodeIfPresent(Bool.self, forKey: .showPet)
            ?? container.decodeIfPresent(Bool.self, forKey: .showTrash)
            ?? true
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(layout, forKey: .layout)
        try container.encode(todoText, forKey: .todoText)
        try container.encode(displayLogo, forKey: .displayLogo)
        try container.encode(displayMenuText, forKey: .displayMenuText)
        try container.encode(showPet, forKey: .showPet)
    }
}

struct UsageSnapshot: Codable, Equatable {
    var usedPercent: Int?
    var remainingPercent: Int?
    var usedLabel: String? = nil
    var remainingLabel: String? = nil
    var resetText: String
    var credits: Double?
    var capturedAt: Date
    var source: String
    var primaryWindowMinutes: Int? = nil
    var secondaryUsedPercent: Int? = nil
    var secondaryRemainingPercent: Int? = nil
    var secondaryWindowMinutes: Int? = nil
    var primaryResetAt: Date? = nil
    var secondaryResetAt: Date? = nil
    var planType: String? = nil
    var hasCredits: Bool? = nil
    var creditsUnlimited: Bool? = nil
    var rateLimitReachedType: String? = nil

    static let empty = UsageSnapshot(
        usedPercent: nil,
        remainingPercent: nil,
        resetText: "等待授权",
        credits: nil,
        capturedAt: .now,
        source: "未连接"
    )

    static let preview = UsageSnapshot(
        usedPercent: 42,
        remainingPercent: 58,
        resetText: "RESET IN 3D",
        credits: nil,
        capturedAt: .now,
        source: "示例数据",
        primaryWindowMinutes: 300,
        secondaryUsedPercent: 18,
        secondaryRemainingPercent: 82,
        secondaryWindowMinutes: 10_080,
        planType: "plus"
    )

    var displayRemaining: String {
        if let remainingPercent { return String(format: "%d%%", remainingPercent) }
        if let remainingLabel { return remainingLabel }
        if let credits { return String(format: "%.0f", credits) }
        return "—"
    }

    var displayUsed: String {
        if let usedPercent { return String(format: "%d%%", usedPercent) }
        if let usedLabel { return usedLabel }
        return "—"
    }

    var displaySecondaryRemaining: String {
        if let secondaryRemainingPercent { return String(format: "%d%%", secondaryRemainingPercent) }
        return "—"
    }

    var windowSummary: String {
        let labels = [windowLabel(primaryWindowMinutes), windowLabel(secondaryWindowMinutes)].compactMap { $0 }
        return labels.isEmpty ? "CODEX" : labels.joined(separator: " / ")
    }

    private func windowLabel(_ minutes: Int?) -> String? {
        guard let minutes, minutes > 0 else { return nil }
        switch minutes {
        case 60: return "1H"
        case 300: return "5H"
        case 1_440: return "DAY"
        case 10_080: return "WEEK"
        case let value where value % 1_440 == 0: return "\(value / 1_440)D"
        case let value where value % 60 == 0: return "\(value / 60)H"
        default: return "\(minutes)M"
        }
    }
}

struct WeatherSnapshot: Equatable {
    var locationName: String
    var temperature: Double?
    var apparentTemperature: Double?
    var high: Double?
    var low: Double?
    var weatherCode: Int?
    var condition: String
    var fetchedAt: Date?

    static let beijing = WeatherSnapshot(
        locationName: "北京",
        temperature: nil,
        apparentTemperature: nil,
        high: nil,
        low: nil,
        weatherCode: nil,
        condition: "等待天气",
        fetchedAt: nil
    )

    var temperatureText: String {
        guard let temperature else { return "—°" }
        return String(format: "%d°", Int(temperature.rounded()))
    }

    var rangeText: String {
        guard let high, let low else { return "H— / L—" }
        return String(format: "H%d°  L%d°", Int(high.rounded()), Int(low.rounded()))
    }
}

struct DeviceConfig {
    var id: String
    var model: String
    var airPageBaseURL: String
    var mqttWebSocketURL: String

    static let `default` = DeviceConfig(
        id: "",
        model: "xteink-x3",
        airPageBaseURL: "https://airpage.yunhug.com",
        mqttWebSocketURL: "wss://mqtt-cn.uipcat.com:8084/mqtt"
    )
}

struct SnapGuide: Identifiable, Equatable {
    enum GuideType: Equatable {
        case vertical
        case horizontal
    }

    var id: String { "\(type == .vertical ? "V" : "H")_\(Int(round(position)))" }
    let type: GuideType
    let position: Double
}

@MainActor
final class AppModel: ObservableObject {
    private static let pushRetryDelayNanoseconds: UInt64 = 10_000_000_000
    private static let maximumPushRetries = 2

    @Published var section: AppSection = .dashboard
    @Published var usage: UsageSnapshot = .empty
    @Published var weather: WeatherSnapshot = .beijing
    @Published var weatherQuery = "北京"
    @Published var deviceID = ""
    @Published var deviceModel = "xteink-x3"
    @Published var airPageBaseURL = "https://airpage.yunhug.com"
    @Published var mqttWebSocketURL = "wss://mqtt-cn.uipcat.com:8084/mqtt"
    @Published var autoRefresh = true
    @Published var refreshMinutes = 10
    @Published var previewData: Data?
    @Published var isSending = false
    @Published var isAuthorized = false
    @Published var isWeatherLoading = false
    @Published var statusMessage = "准备就绪"
    @Published var lastUpdated: Date?
    @Published var lastError: String?
    @Published var showCodexBrowser = false
    @Published var showQRCodeScanner = false
    @Published var pairingScanMessage: String?
    @Published var displayLayout: DisplayLayout = .default
    @Published var todoText = "整理今天的 Codex 任务\n检查天气\n推送到 Xteink X3"
    @Published var useAppleReminders = false
    @Published var reminderListID = ""
    @Published var reminderLists: [ReminderListOption] = []
    @Published var appleReminderText = ""
    @Published var reminderStatus = "尚未读取"
    @Published var isLoadingReminders = false
    @Published var displayLogo = ""
    @Published var displayMenuText = "File   Edit   View   Label"
    @Published var showPet = true
    @Published var selectedDisplayItem: DisplayItem?
    @Published var displayPresetName = ""
    @Published var selectedDisplayPresetID = ""
    @Published var displayPresets: [DisplayPreset] = []
    @Published var activeSnapGuides: [SnapGuide] = []
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false

    private var undoStack: [DisplayLayout] = []
    private var redoStack: [DisplayLayout] = []
    private var layoutBeforeCurrentDrag: DisplayLayout? = nil

    @Published var haConfig: HomeAssistantConfig = .default
    @Published var haSnapshot: HomeAssistantSnapshot = .mock(isConfigured: false)
    @Published var isHALoading = false
    @Published var haStatusMessage = "未配置"
    @Published var haAvailableEntities: [HAEntityItem] = []

    let codexAuth = CodexAppServerController()
    private let defaults = UserDefaults.standard
    private var refreshTimer: Timer?
    private var refreshInFlight = false
    private var pushRetryCount = 0
    private var interactionStartFrames: [DisplayItem: DisplayFrame] = [:]
    private var activeInteractionItem: DisplayItem?
    private var activeInteractionIsResize = false
    private var lastSnappedGuideIDs: Set<String> = []

    init() {
        deviceID = defaults.string(forKey: "deviceID") ?? ""
        deviceModel = defaults.string(forKey: "deviceModel") ?? "xteink-x3"
        airPageBaseURL = defaults.string(forKey: "airPageBaseURL") ?? DeviceConfig.default.airPageBaseURL
        mqttWebSocketURL = defaults.string(forKey: "mqttWebSocketURL") ?? DeviceConfig.default.mqttWebSocketURL
        weatherQuery = defaults.string(forKey: "weatherQuery") ?? "北京"
        autoRefresh = defaults.object(forKey: "autoRefresh") as? Bool ?? true
        refreshMinutes = max(5, defaults.integer(forKey: "refreshMinutes"))
        if defaults.object(forKey: "refreshMinutes") == nil { refreshMinutes = 10 }
        todoText = defaults.string(forKey: "todoText") ?? todoText
        useAppleReminders = defaults.object(forKey: "useAppleReminders") as? Bool ?? false
        reminderListID = defaults.string(forKey: "reminderListID") ?? ""
        displayLogo = defaults.string(forKey: "displayLogo") ?? displayLogo
        displayMenuText = defaults.string(forKey: "displayMenuText") ?? displayMenuText
        showPet = defaults.object(forKey: "showPet") as? Bool
            ?? (defaults.object(forKey: "showTrash") as? Bool ?? true)
        if let data = defaults.data(forKey: "haConfig"),
           let saved = try? JSONDecoder().decode(HomeAssistantConfig.self, from: data) {
            haConfig = saved
        }
        if let data = defaults.data(forKey: "haSnapshot"),
           let saved = try? JSONDecoder().decode(HomeAssistantSnapshot.self, from: data) {
            haSnapshot = saved
        }
        if let data = defaults.data(forKey: "displayLayout"),
           let saved = try? JSONDecoder().decode(DisplayLayout.self, from: data) {
            displayLayout = saved
        }
        displayLayout.ensureAllItems()
        if let data = defaults.data(forKey: "displayPresets"),
           let saved = try? JSONDecoder().decode([DisplayPreset].self, from: data) {
            displayPresets = saved
        }
        if let data = defaults.data(forKey: "usageSnapshot"),
           let saved = try? JSONDecoder().decode(UsageSnapshot.self, from: data) {
            usage = saved
            isAuthorized = saved.source != "未连接"
            lastUpdated = saved.capturedAt
        }
        rebuildPreview()
        if useAppleReminders {
            refreshAppleReminders()
        }
        if !haConfig.baseURL.isEmpty && !haConfig.token.isEmpty {
            refreshHomeAssistant()
        }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkAutomaticRefresh()
            }
        }
    }

    var displayedTodoText: String {
        guard useAppleReminders else { return todoText }
        return appleReminderText.isEmpty ? "暂无未完成提醒" : appleReminderText
    }

    var deviceIDIsValid: Bool {
        deviceID.count == 16 && deviceID.allSatisfy { $0.isASCII && $0.isLetter || $0.isNumber }
    }

    var deviceURL: URL? {
        guard deviceIDIsValid else { return nil }
        let base = airPageBaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return URL(string: "\(base)/?id=\(deviceID)&type=\(deviceModel)")
    }

    var deviceConfig: DeviceConfig {
        DeviceConfig(id: deviceID, model: deviceModel, airPageBaseURL: airPageBaseURL, mqttWebSocketURL: mqttWebSocketURL)
    }

    func persistSettings() {
        defaults.set(deviceID, forKey: "deviceID")
        defaults.set(deviceModel, forKey: "deviceModel")
        defaults.set(airPageBaseURL, forKey: "airPageBaseURL")
        defaults.set(mqttWebSocketURL, forKey: "mqttWebSocketURL")
        defaults.set(weatherQuery, forKey: "weatherQuery")
        defaults.set(autoRefresh, forKey: "autoRefresh")
        defaults.set(refreshMinutes, forKey: "refreshMinutes")
        defaults.set(todoText, forKey: "todoText")
        defaults.set(useAppleReminders, forKey: "useAppleReminders")
        defaults.set(reminderListID, forKey: "reminderListID")
        defaults.set(displayLogo, forKey: "displayLogo")
        defaults.set(displayMenuText, forKey: "displayMenuText")
        defaults.set(showPet, forKey: "showPet")
        if let data = try? JSONEncoder().encode(haConfig) {
            defaults.set(data, forKey: "haConfig")
        }
        if let data = try? JSONEncoder().encode(haSnapshot) {
            defaults.set(data, forKey: "haSnapshot")
        }
        if let data = try? JSONEncoder().encode(displayLayout) {
            defaults.set(data, forKey: "displayLayout")
        }
        if let data = try? JSONEncoder().encode(displayPresets) {
            defaults.set(data, forKey: "displayPresets")
        }
    }

    func applyUsage(_ snapshot: UsageSnapshot) {
        usage = snapshot
        isAuthorized = snapshot.source != "未连接"
        lastUpdated = snapshot.capturedAt
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: "usageSnapshot")
        }
        rebuildPreview()
    }

    private func checkAutomaticRefresh() {
        guard autoRefresh,
              isAuthorized,
              !refreshInFlight,
              !codexAuth.isLoading else { return }
        let lastRefresh = lastUpdated ?? usage.capturedAt
        guard Date().timeIntervalSince(lastRefresh) >= Double(refreshMinutes * 60) else { return }

        codexAuth.refreshUsage { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let snapshot):
                self.applyUsage(snapshot)
                self.performUpdate()
            case .failure(let error):
                self.lastError = "Codex 用量刷新失败：\(error.localizedDescription)"
            }
        }
    }

    func rebuildPreview() {
        let rendered = RetroDisplayRenderer.render(
            usage: usage,
            weather: weather,
            homeAssistant: haSnapshot,
            deviceModel: deviceModel,
            updatedAt: lastUpdated ?? .now,
            layout: displayLayout,
            todoText: displayedTodoText,
            menuLogo: displayLogo,
            menuText: displayMenuText,
            showPet: showPet,
            petFrame: CodexPetFrameProvider.shared.currentFrame()
        )
        previewData = rendered.pngData
    }

    func setWeather(_ snapshot: WeatherSnapshot) {
        weather = snapshot
        rebuildPreview()
    }

    func refreshHomeAssistantIfNeeded() async {
        guard !haConfig.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        do {
            let nextSnapshot = try await HomeAssistantService.shared.fetchSnapshot(config: haConfig)
            await MainActor.run {
                self.haSnapshot = nextSnapshot
                self.haStatusMessage = "已同步 · \(Self.timeString(.now))"
                self.persistSettings()
                self.rebuildPreview()
            }
        } catch {
            await MainActor.run {
                self.haStatusMessage = "同步失败：\(error.localizedDescription)"
            }
        }
    }

    func refreshHomeAssistant() {
        guard !isHALoading else { return }
        isHALoading = true
        haStatusMessage = "正在读取 Home Assistant…"
        Task {
            do {
                let nextSnapshot = try await HomeAssistantService.shared.fetchSnapshot(config: haConfig)
                await MainActor.run {
                    self.haSnapshot = nextSnapshot
                    self.haStatusMessage = "读取成功 · \(Self.timeString(.now))"
                    self.isHALoading = false
                    self.persistSettings()
                    self.rebuildPreview()
                }
            } catch {
                await MainActor.run {
                    self.haStatusMessage = "读取失败：\(error.localizedDescription)"
                    self.isHALoading = false
                }
            }
        }
    }

    func testHomeAssistantConnection(url: String, token: String) async -> (success: Bool, message: String) {
        do {
            let msg = try await HomeAssistantService.shared.testConnection(url: url, token: token)
            return (true, msg)
        } catch {
            return (false, error.localizedDescription)
        }
    }

    func fetchHomeAssistantEntities(url: String, token: String) async -> [HAEntityItem] {
        do {
            let list = try await HomeAssistantService.shared.fetchEntities(url: url, token: token)
            await MainActor.run {
                self.haAvailableEntities = list
            }
            return list
        } catch {
            return []
        }
    }

    func setHomeAssistantConfig(_ config: HomeAssistantConfig) {
        haConfig = config
        persistSettings()
        refreshHomeAssistant()
    }

    func performUpdate(manual: Bool = false) {
        guard !refreshInFlight else { return }
        refreshInFlight = true
        isSending = deviceIDIsValid
        statusMessage = manual ? "正在手动刷新…" : "正在更新数据…"
        lastError = nil
        let query = weatherQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "北京" : weatherQuery
        let config = deviceConfig

        Task {
            var nextWeather = weather
            do {
                nextWeather = try await WeatherService.shared.fetch(query: query)
                await MainActor.run { self.setWeather(nextWeather) }
            } catch {
                await MainActor.run { self.lastError = "天气更新失败：\(error.localizedDescription)" }
            }

            await self.refreshAppleRemindersIfNeeded()
            await self.refreshHomeAssistantIfNeeded()

            let now = Date()
            let rendered = await MainActor.run {
                self.lastUpdated = now
                self.rebuildPreview()
                return RetroDisplayRenderer.render(
                    usage: self.usage,
                    weather: self.weather,
                    homeAssistant: self.haSnapshot,
                    deviceModel: self.deviceModel,
                    updatedAt: now,
                    layout: self.displayLayout,
                    todoText: self.displayedTodoText,
                    menuLogo: self.displayLogo,
                    menuText: self.displayMenuText,
                    showPet: self.showPet,
                    petFrame: CodexPetFrameProvider.shared.currentFrame()
                )
            }

            if config.id.count == 16 {
                do {
                    try await pushWithRetries(rendered.bmpData, config: config)
                    await MainActor.run {
                        self.statusMessage = "已推送 · \(Self.timeString(now))"
                        self.isSending = false
                        self.refreshInFlight = false
                    }
                } catch {
                    await MainActor.run {
                        self.statusMessage = self.pushRetryCount > 0
                            ? "推送失败，已重试 \(self.pushRetryCount) 次；等待下一次刷新"
                            : "推送失败；等待下一次刷新"
                        self.lastError = error.localizedDescription
                        self.isSending = false
                        self.refreshInFlight = false
                    }
                }
            } else {
                await MainActor.run {
                    self.statusMessage = "预览已更新 · 请先配对设备"
                    self.isSending = false
                    self.refreshInFlight = false
                }
            }
        }
    }

    private func pushWithRetries(_ imageData: Data, config: DeviceConfig) async throws {
        pushRetryCount = 0
        var retryCount = 0
        var imageUploaded = false
        while true {
            do {
                if !imageUploaded {
                    statusMessage = "正在上传图片…"
                    try await AirPageService.shared.uploadImage(imageData, config: config)
                    imageUploaded = true
                }
                statusMessage = "正在发送刷新通知…"
                try await AirPageService.shared.notifyRefresh(config: config)
                return
            } catch {
                guard Self.shouldRetryPush(error), retryCount < Self.maximumPushRetries else { throw error }
                retryCount += 1
                pushRetryCount = retryCount
                let failedStage = imageUploaded ? "刷新通知失败" : "推送失败"
                statusMessage = "\(failedStage)，10 秒后重试（\(retryCount)/\(Self.maximumPushRetries)）"
                try await Task.sleep(nanoseconds: Self.pushRetryDelayNanoseconds)
                statusMessage = imageUploaded
                    ? "正在重试刷新通知（\(retryCount)/\(Self.maximumPushRetries)）…"
                    : "正在重试推送（\(retryCount)/\(Self.maximumPushRetries)）…"
            }
        }
    }

    private static func shouldRetryPush(_ error: Error) -> Bool {
        if error is CancellationError || Task.isCancelled { return false }
        if let urlError = error as? URLError {
            return urlError.code != .cancelled
        }
        if let serviceError = error as? ServiceError {
            switch serviceError {
            case .http(let status, _):
                return status == 408 || status == 425 || status == 429 || (500...599).contains(status)
            case .mqtt, .invalidResponse:
                return true
            case .invalidURL, .server, .usageNotFound, .codexUnavailable, .codex, .reminders, .homeAssistant:
                return false
            }
        }
        return true
    }

    func exportPreview() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "codex-board-x3.bmp"
        panel.allowedContentTypes = [.bmp]
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            let rendered = RetroDisplayRenderer.render(
                usage: usage,
                weather: weather,
                homeAssistant: haSnapshot,
                deviceModel: deviceModel,
                updatedAt: lastUpdated ?? .now,
                layout: displayLayout,
                todoText: displayedTodoText,
                menuLogo: displayLogo,
                menuText: displayMenuText,
                showPet: showPet,
                petFrame: CodexPetFrameProvider.shared.currentFrame()
            )
            do {
                try rendered.bmpData.write(to: url, options: .atomic)
                statusMessage = "已导出 X3 图片"
            } catch {
                lastError = "导出失败：\(error.localizedDescription)"
            }
        }
    }

    func setUseAppleReminders(_ enabled: Bool) {
        useAppleReminders = enabled
        persistSettings()
        if enabled {
            refreshAppleReminders()
        } else {
            reminderStatus = "已切换为手动待办"
            rebuildPreview()
        }
    }

    func setReminderListID(_ listID: String) {
        reminderListID = listID
        persistSettings()
        if useAppleReminders {
            refreshAppleReminders()
        }
    }

    func refreshAppleReminders() {
        guard useAppleReminders else { return }
        Task { @MainActor in
            await refreshAppleRemindersIfNeeded()
        }
    }

    private func refreshAppleRemindersIfNeeded() async {
        guard useAppleReminders else { return }
        isLoadingReminders = true
        reminderStatus = "正在读取 Apple 提醒事项…"
        let result = await AppleRemindersService.shared.fetch(listID: reminderListID)
        isLoadingReminders = false
        switch result {
        case .success(let fetched):
            reminderLists = fetched.lists
            if !reminderListID.isEmpty && !fetched.lists.contains(where: { $0.id == reminderListID }) {
                reminderListID = ""
                persistSettings()
            }
            appleReminderText = fetched.text
            reminderStatus = "已读取 \(fetched.titles.count) 项未完成提醒"
            lastError = nil
            rebuildPreview()
        case .failure(let error):
            reminderStatus = error.localizedDescription
        }
    }

    func isDisplayItemVisible(_ item: DisplayItem) -> Bool {
        displayLayout.window(for: item).isVisible
    }

    func pushUndoCheckpoint(_ layout: DisplayLayout? = nil) {
        let snapshot = layout ?? displayLayout
        if undoStack.last != snapshot {
            undoStack.append(snapshot)
            if undoStack.count > 50 {
                undoStack.removeFirst()
            }
            redoStack.removeAll()
            updateUndoRedoState()
        }
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(displayLayout)
        displayLayout = previous
        persistSettings()
        rebuildPreview()
        updateUndoRedoState()
        statusMessage = "已撤销布局操作 (⌘Z)"
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(displayLayout)
        displayLayout = next
        persistSettings()
        rebuildPreview()
        updateUndoRedoState()
        statusMessage = "已重做布局操作 (⇧⌘Z)"
    }

    private func updateUndoRedoState() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
    }

    func setDisplayItemVisible(_ item: DisplayItem, visible: Bool) {
        pushUndoCheckpoint()
        var next = displayLayout
        next.setVisible(visible, for: item)
        next.autoArrangeVisible()
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func setDisplayOrientation(_ orientation: DisplayOrientation) {
        pushUndoCheckpoint()
        var next = displayLayout
        next.setOrientation(orientation)
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func setDisplayPalette(_ palette: DisplayPalette) {
        guard displayLayout.palette != palette else { return }
        pushUndoCheckpoint()
        displayLayout.palette = palette
        persistSettings()
        rebuildPreview()
    }

    func setDisplayShape(_ shape: DisplayShape, for item: DisplayItem) {
        pushUndoCheckpoint()
        var next = displayLayout
        next.setShape(shape, for: item)
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func moveDisplayItem(_ item: DisplayItem, towardFront: Bool) {
        pushUndoCheckpoint()
        var next = displayLayout
        next.moveLayer(item, towardFront: towardFront)
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func autoArrangeDisplay() {
        pushUndoCheckpoint()
        var next = displayLayout
        next.autoArrangeVisible()
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func saveDisplayPreset() {
        let trimmedName = displayPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmedName.isEmpty ? "布局 \(displayPresets.count + 1)" : trimmedName
        let preset = DisplayPreset(
            id: displayPresets.first(where: { $0.name == name })?.id ?? UUID().uuidString,
            name: name,
            layout: displayLayout,
            todoText: todoText,
            displayLogo: displayLogo,
            displayMenuText: displayMenuText,
            showPet: showPet
        )
        if let index = displayPresets.firstIndex(where: { $0.id == preset.id }) {
            displayPresets[index] = preset
        } else {
            displayPresets.append(preset)
        }
        displayPresetName = name
        selectedDisplayPresetID = preset.id
        persistSettings()
        statusMessage = "已保存布局：\(name)"
    }

    func loadSelectedDisplayPreset() {
        guard let preset = displayPresets.first(where: { $0.id == selectedDisplayPresetID }) else { return }
        pushUndoCheckpoint()
        var nextLayout = preset.layout
        nextLayout.ensureAllItems()
        displayLayout = nextLayout
        todoText = preset.todoText
        displayLogo = preset.displayLogo
        displayMenuText = preset.displayMenuText
        showPet = preset.showPet
        displayPresetName = preset.name
        persistSettings()
        rebuildPreview()
        statusMessage = "已载入布局：\(preset.name)"
    }

    func deleteSelectedDisplayPreset() {
        guard let index = displayPresets.firstIndex(where: { $0.id == selectedDisplayPresetID }) else { return }
        let removedName = displayPresets[index].name
        displayPresets.remove(at: index)
        selectedDisplayPresetID = ""
        persistSettings()
        statusMessage = "已删除布局：\(removedName)"
    }

    func displayWindow(_ item: DisplayItem) -> DisplayWindow {
        displayLayout.window(for: item)
    }

    func beginWindowInteraction(_ item: DisplayItem) {
        if activeInteractionItem == nil {
            activeInteractionItem = item
        }
        selectedDisplayItem = item
        if layoutBeforeCurrentDrag == nil {
            layoutBeforeCurrentDrag = displayLayout
        }
        if interactionStartFrames[item] == nil {
            interactionStartFrames[item] = displayLayout.window(for: item).frame
        }
    }

    func beginWindowDrag(at location: CGPoint, canvasSize: CGSize) {
        guard activeInteractionItem == nil else { return }
        let scaleX = canvasSize.width / CGFloat(displayLayout.canvasWidth)
        let scaleY = canvasSize.height / CGFloat(displayLayout.canvasHeight)
        let canvasX = Double(location.x / max(scaleX, 0.001))
        let canvasY = Double(location.y / max(scaleY, 0.001))
        let windows = displayLayout.visibleWindows.reversed()
        guard let target = windows.first(where: { window in
            let frame = window.frame
            return canvasX >= frame.x && canvasX <= frame.x + frame.width
                && canvasY >= frame.y && canvasY <= frame.y + frame.height
        }) else { return }

        let targetFrame = target.frame
        let isResizeHandle = canvasX >= targetFrame.x + targetFrame.width - 30
            && canvasX <= targetFrame.x + targetFrame.width + 2
            && canvasY >= targetFrame.y + targetFrame.height - 30
            && canvasY <= targetFrame.y + targetFrame.height + 2
        if isResizeHandle {
            beginWindowResize(target.id)
        } else {
            beginWindowInteraction(target.id)
        }
    }

    func updateActiveWindowDrag(translation: CGSize, scaleX: CGFloat, scaleY: CGFloat) {
        guard let item = activeInteractionItem else { return }
        if activeInteractionIsResize {
            updateWindowResize(item, translation: translation, scaleX: scaleX, scaleY: scaleY)
        } else {
            updateWindowDrag(item, translation: translation, scaleX: scaleX, scaleY: scaleY)
        }
    }

    func endActiveWindowDrag() {
        guard let item = activeInteractionItem else { return }
        endWindowInteraction(item)
    }

    func beginWindowResize(_ item: DisplayItem) {
        activeInteractionIsResize = true
        beginWindowInteraction(item)
    }

    func updateWindowDrag(_ item: DisplayItem, translation: CGSize, scaleX: CGFloat, scaleY: CGFloat) {
        beginWindowInteraction(item)
        guard let start = interactionStartFrames[item] else { return }
        let rawX = start.x + Double(translation.width / max(scaleX, 0.001))
        let rawY = start.y + Double(translation.height / max(scaleY, 0.001))
        let currentWindow = displayLayout.window(for: item)
        let rawFrame = DisplayFrame(
            x: rawX,
            y: rawY,
            width: currentWindow.frame.width,
            height: currentWindow.frame.height
        )

        let (snappedFrame, guides) = calculateSnapping(
            for: item,
            tentativeFrame: rawFrame,
            isResize: false
        )

        triggerHapticsIfGuidesChanged(guides)
        activeSnapGuides = guides
        updateWindowFrame(snappedFrame, for: item)
    }

    func updateWindowResize(_ item: DisplayItem, translation: CGSize, scaleX: CGFloat, scaleY: CGFloat) {
        beginWindowInteraction(item)
        guard let start = interactionStartFrames[item] else { return }
        let minimum = displayLayout.minimumSize(for: item)
        let maxW = Double(displayLayout.canvasWidth) - 48.0
        let maxH = Double(displayLayout.canvasHeight) - 90.0

        var rawWidth = max(minimum.width, min(maxW, start.width + Double(translation.width / max(scaleX, 0.001))))
        var rawHeight = max(minimum.height, min(maxH, start.height + Double(translation.height / max(scaleY, 0.001))))
        if displayLayout.window(for: item).shape == .square {
            let side = max(max(minimum.width, minimum.height), min(min(maxW, maxH), max(rawWidth, rawHeight)))
            rawWidth = side
            rawHeight = side
        }
        let rawFrame = DisplayFrame(
            x: start.x,
            y: start.y,
            width: rawWidth,
            height: rawHeight
        )

        let (snappedFrame, guides) = calculateSnapping(
            for: item,
            tentativeFrame: rawFrame,
            isResize: true
        )

        triggerHapticsIfGuidesChanged(guides)
        activeSnapGuides = guides
        updateWindowFrame(snappedFrame, for: item)
    }

    func endWindowInteraction(_ item: DisplayItem) {
        interactionStartFrames.removeValue(forKey: item)
        if activeInteractionItem == item {
            activeInteractionItem = nil
        }
        activeInteractionIsResize = false
        activeSnapGuides = []
        lastSnappedGuideIDs = []
        if let initialLayout = layoutBeforeCurrentDrag {
            if initialLayout != displayLayout {
                pushUndoCheckpoint(initialLayout)
            }
            layoutBeforeCurrentDrag = nil
        }
        persistSettings()
        rebuildPreview()
    }

    private func triggerHapticsIfGuidesChanged(_ guides: [SnapGuide]) {
        let currentIDs = Set(guides.map(\.id))
        if !currentIDs.isEmpty && currentIDs != lastSnappedGuideIDs {
            NSHapticFeedbackManager.defaultPerformer.perform(
                .alignment,
                performanceTime: .default
            )
        }
        lastSnappedGuideIDs = currentIDs
    }

    private func calculateSnapping(
        for item: DisplayItem,
        tentativeFrame: DisplayFrame,
        isResize: Bool
    ) -> (DisplayFrame, [SnapGuide]) {
        let threshold: Double = 8.0
        var frame = tentativeFrame
        var guides: [SnapGuide] = []

        let canvasW = Double(displayLayout.canvasWidth)
        let canvasH = Double(displayLayout.canvasHeight)

        // Candidate X guides (canvas margins, center, right margin)
        var candidateXs: [Double] = [
            24.0,
            canvasW / 2.0,
            canvasW - 24.0
        ]

        // Candidate Y guides (menu bottom margin 52, center, bottom margin)
        var candidateYs: [Double] = [
            52.0,
            canvasH / 2.0,
            canvasH - 24.0
        ]

        // Other visible windows
        let otherWindows = displayLayout.visibleWindows.filter { $0.id != item }
        for other in otherWindows {
            let of = other.frame
            candidateXs.append(of.x)
            candidateXs.append(of.x + of.width / 2.0)
            candidateXs.append(of.x + of.width)
            candidateXs.append(of.x + of.width + 12.0)
            candidateXs.append(of.x - 12.0)

            candidateYs.append(of.y)
            candidateYs.append(of.y + of.height / 2.0)
            candidateYs.append(of.y + of.height)
            candidateYs.append(of.y + of.height + 12.0)
            candidateYs.append(of.y - 12.0)
        }

        if !isResize {
            // Drag/Move snapping
            var bestDeltaX: Double? = nil
            var matchedGuideX: Double? = nil

            let testXs = [
                frame.x,
                frame.x + frame.width / 2.0,
                frame.x + frame.width
            ]

            for test in testXs {
                for target in candidateXs {
                    let diff = target - test
                    if abs(diff) <= threshold {
                        if bestDeltaX == nil || abs(diff) < abs(bestDeltaX!) {
                            bestDeltaX = diff
                            matchedGuideX = target
                        }
                    }
                }
            }

            if let delta = bestDeltaX, let guideX = matchedGuideX {
                frame.x += delta
                guides.append(SnapGuide(type: .vertical, position: guideX))
            }

            var bestDeltaY: Double? = nil
            var matchedGuideY: Double? = nil

            let testYs = [
                frame.y,
                frame.y + frame.height / 2.0,
                frame.y + frame.height
            ]

            for test in testYs {
                for target in candidateYs {
                    let diff = target - test
                    if abs(diff) <= threshold {
                        if bestDeltaY == nil || abs(diff) < abs(bestDeltaY!) {
                            bestDeltaY = diff
                            matchedGuideY = target
                        }
                    }
                }
            }

            if let delta = bestDeltaY, let guideY = matchedGuideY {
                frame.y += delta
                guides.append(SnapGuide(type: .horizontal, position: guideY))
            }
        } else {
            // Resize snapping
            let minimum = displayLayout.minimumSize(for: item)
            let rightEdge = frame.x + frame.width
            var bestDeltaW: Double? = nil
            var matchedGuideX: Double? = nil

            for target in candidateXs {
                let diff = target - rightEdge
                if abs(diff) <= threshold {
                    if bestDeltaW == nil || abs(diff) < abs(bestDeltaW!) {
                        bestDeltaW = diff
                        matchedGuideX = target
                    }
                }
            }
            if let delta = bestDeltaW, let guideX = matchedGuideX {
                frame.width = max(minimum.width, frame.width + delta)
                guides.append(SnapGuide(type: .vertical, position: guideX))
            }

            let bottomEdge = frame.y + frame.height
            var bestDeltaH: Double? = nil
            var matchedGuideY: Double? = nil

            for target in candidateYs {
                let diff = target - bottomEdge
                if abs(diff) <= threshold {
                    if bestDeltaH == nil || abs(diff) < abs(bestDeltaH!) {
                        bestDeltaH = diff
                        matchedGuideY = target
                    }
                }
            }
            if let delta = bestDeltaH, let guideY = matchedGuideY {
                frame.height = max(minimum.height, frame.height + delta)
                guides.append(SnapGuide(type: .horizontal, position: guideY))
            }

            if displayLayout.window(for: item).shape == .square {
                let side = max(max(minimum.width, minimum.height), max(frame.width, frame.height))
                frame.width = side
                frame.height = side
            }
        }

        return (frame, guides)
    }

    private func updateWindowFrame(_ frame: DisplayFrame, for item: DisplayItem) {
        var next = displayLayout
        next.setFrame(frame, for: item)
        displayLayout = next
        rebuildPreview()
    }

    private static func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
