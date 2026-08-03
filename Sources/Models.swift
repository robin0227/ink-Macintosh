import AppKit
import Combine
import Foundation

enum AppSection: String, CaseIterable, Identifiable {
    case dashboard
    case codex
    case weather
    case device

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "显示板"
        case .codex: return "Codex 授权"
        case .weather: return "天气位置"
        case .device: return "设备配对"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: return "rectangle.on.rectangle"
        case .codex: return "chevron.left.forwardslash.chevron.right"
        case .weather: return "cloud.sun"
        case .device: return "dot.radiowaves.left.and.right"
        }
    }
}

enum DisplayItem: String, CaseIterable, Codable, Hashable, Identifiable {
    case codex
    case weather
    case todo
    case week

    var id: String { rawValue }

    var title: String {
        switch self {
        case .codex: return "CodexBoard"
        case .weather: return "天气"
        case .todo: return "待办事项"
        case .week: return "周历"
        }
    }

    var icon: String {
        switch self {
        case .codex: return "chevron.left.forwardslash.chevron.right"
        case .weather: return "cloud.sun"
        case .todo: return "checklist"
        case .week: return "calendar"
        }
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
            frame: DisplayFrame(x: 42, y: 97, width: 444, height: 300),
            zIndex: 0
        ),
        DisplayWindow(
            id: .weather,
            isVisible: true,
            shape: .rectangle,
            frame: DisplayFrame(x: 62, y: 497, width: 404, height: 150),
            zIndex: 1
        ),
        DisplayWindow(
            id: .todo,
            isVisible: false,
            shape: .rectangle,
            frame: DisplayFrame(x: 62, y: 280, width: 220, height: 300),
            zIndex: 2
        ),
        DisplayWindow(
            id: .week,
            isVisible: false,
            shape: .rectangle,
            frame: DisplayFrame(x: 62, y: 300, width: 404, height: 210),
            zIndex: 3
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
                x: current.x + (current.width - side) / 2,
                y: current.y + (current.height - side) / 2,
                width: side,
                height: side
            )
        } else {
            let preset = defaultFrame(for: item)
            let centerX = current.x + current.width / 2
            let centerY = current.y + current.height / 2
            windows[index].frame = DisplayFrame(
                x: centerX - preset.width / 2,
                y: centerY - preset.height / 2,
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
        if visible == Set([.codex, .weather, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 55, width: 444, height: 220), for: .codex)
            setDefaultFrame(DisplayFrame(x: 62, y: 295, width: 220, height: 250), for: .todo)
            setDefaultFrame(DisplayFrame(x: 280, y: 295, width: 240, height: 240), for: .week)
            setDefaultFrame(DisplayFrame(x: 62, y: 590, width: 404, height: 145), for: .weather)
        } else if visible == Set([.codex, .weather, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 65, width: 444, height: 220), for: .codex)
            setDefaultFrame(DisplayFrame(x: 62, y: 315, width: 404, height: 150), for: .week)
            setDefaultFrame(DisplayFrame(x: 62, y: 495, width: 404, height: 160), for: .weather)
        } else if visible == Set([.codex, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 65, width: 444, height: 260), for: .codex)
            setDefaultFrame(DisplayFrame(x: 62, y: 345, width: 220, height: 200), for: .todo)
            setDefaultFrame(DisplayFrame(x: 280, y: 345, width: 240, height: 220), for: .week)
        } else if visible == Set([.weather, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 62, y: 165, width: 220, height: 180), for: .todo)
            setDefaultFrame(DisplayFrame(x: 280, y: 165, width: 240, height: 220), for: .week)
            setDefaultFrame(DisplayFrame(x: 62, y: 405, width: 404, height: 150), for: .weather)
        } else if visible == Set([.codex, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 90, width: 444, height: 300), for: .codex)
            setDefaultFrame(DisplayFrame(x: 62, y: 430, width: 404, height: 180), for: .week)
        } else if visible == Set([.weather, .week]) {
            setDefaultFrame(DisplayFrame(x: 62, y: 250, width: 404, height: 180), for: .week)
            setDefaultFrame(DisplayFrame(x: 62, y: 450, width: 404, height: 180), for: .weather)
        } else if visible == Set([.todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 62, y: 220, width: 220, height: 220), for: .todo)
            setDefaultFrame(DisplayFrame(x: 280, y: 220, width: 240, height: 220), for: .week)
        } else if visible == Set([.week]) {
            setDefaultFrame(DisplayFrame(x: 62, y: 285, width: 404, height: 220), for: .week)
        } else if visible == Set([.codex, .weather, .todo]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 65, width: 444, height: 250), for: .codex)
            setDefaultFrame(DisplayFrame(x: 62, y: 335, width: 220, height: 200), for: .todo)
            setDefaultFrame(DisplayFrame(x: 300, y: 335, width: 210, height: 150), for: .weather)
        } else if visible == Set([.codex, .weather]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 97, width: 444, height: 300), for: .codex)
            setDefaultFrame(DisplayFrame(x: 62, y: 497, width: 404, height: 150), for: .weather)
        } else if visible == Set([.codex, .todo]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 70, width: 444, height: 310), for: .codex)
            setDefaultFrame(DisplayFrame(x: 62, y: 415, width: 220, height: 240), for: .todo)
        } else if visible == Set([.weather, .todo]) {
            setDefaultFrame(DisplayFrame(x: 62, y: 235, width: 220, height: 200), for: .todo)
            setDefaultFrame(DisplayFrame(x: 300, y: 235, width: 210, height: 150), for: .weather)
        } else if visible == Set([.codex]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 190, width: 444, height: 360), for: .codex)
        } else if visible == Set([.weather]) {
            setDefaultFrame(DisplayFrame(x: 62, y: 320, width: 404, height: 150), for: .weather)
        } else if visible == Set([.todo]) {
            setDefaultFrame(DisplayFrame(x: 62, y: 270, width: 220, height: 300), for: .todo)
        }
    }

    private mutating func autoArrangeLandscapeVisible() {
        let visible = Set(windows.filter(\.isVisible).map(\.id))
        if visible == Set([.codex, .weather, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 55, width: 250, height: 210), for: .codex)
            setDefaultFrame(DisplayFrame(x: 310, y: 55, width: 190, height: 210), for: .todo)
            setDefaultFrame(DisplayFrame(x: 510, y: 55, width: 240, height: 210), for: .week)
            setDefaultFrame(DisplayFrame(x: 42, y: 285, width: 708, height: 170), for: .weather)
        } else if visible == Set([.codex, .weather, .todo]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 55, width: 360, height: 220), for: .codex)
            setDefaultFrame(DisplayFrame(x: 420, y: 55, width: 330, height: 160), for: .weather)
            setDefaultFrame(DisplayFrame(x: 42, y: 300, width: 708, height: 155), for: .todo)
        } else if visible == Set([.codex, .weather, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 55, width: 360, height: 220), for: .codex)
            setDefaultFrame(DisplayFrame(x: 420, y: 55, width: 330, height: 200), for: .week)
            setDefaultFrame(DisplayFrame(x: 42, y: 300, width: 708, height: 155), for: .weather)
        } else if visible == Set([.codex, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 55, width: 360, height: 220), for: .codex)
            setDefaultFrame(DisplayFrame(x: 420, y: 55, width: 190, height: 210), for: .todo)
            setDefaultFrame(DisplayFrame(x: 620, y: 55, width: 130, height: 210), for: .week)
        } else if visible == Set([.weather, .todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 55, width: 190, height: 210), for: .todo)
            setDefaultFrame(DisplayFrame(x: 252, y: 55, width: 240, height: 210), for: .week)
            setDefaultFrame(DisplayFrame(x: 512, y: 55, width: 238, height: 170), for: .weather)
        } else if visible == Set([.codex, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 85, width: 390, height: 330), for: .codex)
            setDefaultFrame(DisplayFrame(x: 462, y: 85, width: 288, height: 250), for: .week)
        } else if visible == Set([.weather, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 85, width: 330, height: 250), for: .week)
            setDefaultFrame(DisplayFrame(x: 402, y: 85, width: 348, height: 190), for: .weather)
        } else if visible == Set([.todo, .week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 85, width: 300, height: 330), for: .todo)
            setDefaultFrame(DisplayFrame(x: 372, y: 85, width: 378, height: 250), for: .week)
        } else if visible == Set([.codex, .weather]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 85, width: 430, height: 300), for: .codex)
            setDefaultFrame(DisplayFrame(x: 492, y: 85, width: 258, height: 180), for: .weather)
        } else if visible == Set([.codex, .todo]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 85, width: 430, height: 300), for: .codex)
            setDefaultFrame(DisplayFrame(x: 492, y: 85, width: 258, height: 260), for: .todo)
        } else if visible == Set([.weather, .todo]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 85, width: 330, height: 250), for: .todo)
            setDefaultFrame(DisplayFrame(x: 402, y: 85, width: 348, height: 190), for: .weather)
        } else if visible == Set([.codex]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 85, width: 708, height: 330), for: .codex)
        } else if visible == Set([.weather]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 165, width: 708, height: 190), for: .weather)
        } else if visible == Set([.todo]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 85, width: 708, height: 330), for: .todo)
        } else if visible == Set([.week]) {
            setDefaultFrame(DisplayFrame(x: 42, y: 140, width: 708, height: 250), for: .week)
        }
    }

    private func defaultFrame(for item: DisplayItem) -> DisplayFrame {
        if orientation == .landscape {
            switch item {
            case .codex: return DisplayFrame(x: 42, y: 97, width: 360, height: 220)
            case .weather: return DisplayFrame(x: 420, y: 320, width: 330, height: 150)
            case .todo: return DisplayFrame(x: 42, y: 320, width: 300, height: 170)
            case .week: return DisplayFrame(x: 420, y: 80, width: 330, height: 210)
            }
        }
        switch item {
        case .codex: return DisplayFrame(x: 42, y: 97, width: 444, height: 300)
        case .weather: return DisplayFrame(x: 62, y: 497, width: 404, height: 150)
        case .todo: return DisplayFrame(x: 62, y: 280, width: 220, height: 300)
        case .week: return DisplayFrame(x: 62, y: 300, width: 404, height: 210)
        }
    }

    private func minimumSize(for item: DisplayItem) -> (width: Double, height: Double) {
        switch item {
        case .codex: return (220, 160)
        case .weather: return (210, 125)
        case .todo: return (190, 100)
        case .week: return (240, 150)
        }
    }

    private mutating func setDefaultFrame(_ frame: DisplayFrame, for item: DisplayItem) {
        guard let index = windows.firstIndex(where: { $0.id == item }) else { return }
        windows[index].frame = frame.clamped(
            canvasWidth: Double(canvasWidth),
            canvasHeight: Double(canvasHeight),
            minWidth: minimumSize(for: item).width,
            minHeight: minimumSize(for: item).height
        )
        if windows[index].shape == .square {
            setShape(.square, for: item)
        }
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

    let codexAuth = CodexAppServerController()
    private let defaults = UserDefaults.standard
    private var refreshTimer: Timer?
    private var refreshInFlight = false
    private var pushRetryCount = 0
    private var interactionStartFrames: [DisplayItem: DisplayFrame] = [:]
    private var activeInteractionItem: DisplayItem?
    private var activeInteractionIsResize = false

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

            let now = Date()
            let rendered = await MainActor.run {
                self.lastUpdated = now
                self.rebuildPreview()
                return RetroDisplayRenderer.render(
                    usage: self.usage,
                    weather: self.weather,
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
            case .invalidURL, .server, .usageNotFound, .codexUnavailable, .codex, .reminders:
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

    func setDisplayItemVisible(_ item: DisplayItem, visible: Bool) {
        var next = displayLayout
        next.setVisible(visible, for: item)
        next.autoArrangeVisible()
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func setDisplayOrientation(_ orientation: DisplayOrientation) {
        var next = displayLayout
        next.setOrientation(orientation)
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func setDisplayPalette(_ palette: DisplayPalette) {
        guard displayLayout.palette != palette else { return }
        displayLayout.palette = palette
        persistSettings()
        rebuildPreview()
    }

    func setDisplayShape(_ shape: DisplayShape, for item: DisplayItem) {
        var next = displayLayout
        next.setShape(shape, for: item)
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func moveDisplayItem(_ item: DisplayItem, towardFront: Bool) {
        var next = displayLayout
        next.moveLayer(item, towardFront: towardFront)
        displayLayout = next
        persistSettings()
        rebuildPreview()
    }

    func autoArrangeDisplay() {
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
        var frame = start
        frame.x += Double(translation.width / max(scaleX, 0.001))
        frame.y += Double(translation.height / max(scaleY, 0.001))
        updateWindowFrame(frame, for: item)
    }

    func updateWindowResize(_ item: DisplayItem, translation: CGSize, scaleX: CGFloat, scaleY: CGFloat) {
        beginWindowInteraction(item)
        guard let start = interactionStartFrames[item] else { return }
        var frame = start
        frame.width += Double(translation.width / max(scaleX, 0.001))
        frame.height += Double(translation.height / max(scaleY, 0.001))
        if displayLayout.window(for: item).shape == .square {
            let side = max(frame.width, frame.height)
            frame.width = side
            frame.height = side
        }
        updateWindowFrame(frame, for: item)
    }

    func endWindowInteraction(_ item: DisplayItem) {
        interactionStartFrames.removeValue(forKey: item)
        if activeInteractionItem == item {
            activeInteractionItem = nil
        }
        activeInteractionIsResize = false
        persistSettings()
        rebuildPreview()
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
