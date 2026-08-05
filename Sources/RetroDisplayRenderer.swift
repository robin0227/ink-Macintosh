import AppKit
import CoreGraphics
import Foundation

struct RenderedDisplay {
    let pngData: Data
    let bmpData: Data
}

enum RetroDisplayRenderer {
    // Xteink X3's native portrait panel.
    static let width = 528
    static let height = 792
    private static let windowTitleHeight: CGFloat = 34
    private static let windowOutlineWidth: CGFloat = 3

    private struct TodoRenderLine {
        let text: String
        let startsTask: Bool
    }

    private struct PetPixel {
        let x: Int
        let y: Int
        let normalValue: Int
    }

    static func render(
        usage: UsageSnapshot,
        weather: WeatherSnapshot,
        deviceModel: String,
        updatedAt: Date,
        layout: DisplayLayout = .default,
        todoText: String = "",
        menuLogo: String = "",
        menuText: String = "File   Edit   View   Label",
        showPet: Bool = true,
        petFrame: NSImage? = nil
    ) -> RenderedDisplay {
        let canvasWidth = layout.canvasWidth
        let canvasHeight = layout.canvasHeight
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: canvasWidth,
            pixelsHigh: canvasHeight,
            bitsPerSample: 8,
            samplesPerPixel: 1,
            hasAlpha: false,
            isPlanar: false,
            colorSpaceName: .calibratedWhite,
            bytesPerRow: canvasWidth,
            bitsPerPixel: 8
        )!

        let graphics = NSGraphicsContext(bitmapImageRep: rep)!
        graphics.shouldAntialias = false
        graphics.imageInterpolation = NSImageInterpolation.none
        let petMask = layout.palette == .whiteOnBlack && showPet
            ? makePetMask(frame: petFrame, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
            : nil
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = graphics

        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight).fill()

        drawOuterFrame(canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        drawMenuBar(logo: menuLogo, text: menuText, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        if showPet {
            drawPet(frame: petFrame, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        }
        for window in layout.visibleWindows {
            let rect = nsRect(for: window.frame, canvasHeight: canvasHeight)
            switch window.id {
            case .codex:
                drawCodexWindow(usage: usage, window: rect)
            case .weather:
                drawWeatherWindow(weather: weather, shape: window.shape, window: rect, orientation: layout.orientation)
            case .todo:
                drawTodoWindow(text: todoText, shape: window.shape, window: rect, orientation: layout.orientation)
            case .week:
                drawWeekWindow(updatedAt: updatedAt, window: rect)
            }
        }
        drawUpdateTime(updatedAt: updatedAt)
        graphics.flushGraphics()
        NSGraphicsContext.current = previous

        quantizeFourLevels(rep, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        let petPixels = petMask.map {
            capturePetPixels(
                from: rep,
                mask: $0,
                frame: petFrame,
                visibleWindows: layout.visibleWindows,
                canvasWidth: canvasWidth,
                canvasHeight: canvasHeight
            )
        } ?? []
        if layout.palette == .whiteOnBlack {
            invertFourLevels(rep, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
            restorePetPixels(petPixels, in: rep)
        }
        let pngData = rep.representation(using: .png, properties: [:]) ?? Data()
        let logicalPixels = Data(bytes: rep.bitmapData!, count: canvasWidth * canvasHeight)
        let devicePixels = physicalPixels(
            from: logicalPixels,
            canvasWidth: canvasWidth,
            canvasHeight: canvasHeight,
            orientation: layout.orientation
        )
        let bmpData = makeBMP2(pixels: devicePixels, width: width, height: height)
        return RenderedDisplay(pngData: pngData, bmpData: bmpData)
    }

    private static func nsRect(for frame: DisplayFrame, canvasHeight: Int) -> NSRect {
        NSRect(
            x: frame.x,
            y: Double(canvasHeight) - frame.y - frame.height,
            width: frame.width,
            height: frame.height
        )
    }

    private static func drawOuterFrame(canvasWidth: Int, canvasHeight: Int) {
        let frame = NSBezierPath(roundedRect: NSRect(x: 2.5, y: 2.5, width: CGFloat(canvasWidth - 5), height: CGFloat(canvasHeight - 5)), xRadius: 13, yRadius: 13)
        frame.lineWidth = 4
        NSColor.black.setStroke()
        frame.stroke()
    }

    private static func drawMenuBar(logo: String, text: String, canvasWidth: Int, canvasHeight: Int) {
        let y = CGFloat(canvasHeight - 42)
        let line = NSBezierPath()
        line.move(to: NSPoint(x: 0, y: y))
        line.line(to: NSPoint(x: CGFloat(canvasWidth), y: y))
        line.lineWidth = 2
        NSColor.black.setStroke()
        line.stroke()

        drawMenuLogo(logo, at: NSPoint(x: 27, y: y + 1))
        drawFittedText(
            text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "File   Edit   View   Label" : text,
            at: NSPoint(x: 78, y: y + 5),
            maxWidth: CGFloat(canvasWidth - 90),
            size: 24,
            weight: .bold
        )
    }

    private static func drawCodexWindow(usage: UsageSnapshot, window: NSRect) {
        let usesCompactLayout = window.width < 320
        let baseWidth: CGFloat = usesCompactLayout ? 220 : 444
        let bodyHeight: CGFloat = usesCompactLayout ? 180 : 258
        let titleHeight = windowTitleHeight
        let scaleX = window.width / baseWidth
        let scaleY = max(0.1, (window.height - titleHeight) / bodyHeight)
        let contentScale = min(scaleX, scaleY)
        let titleScale = min(1, scaleX)
        let originX = window.minX
        let originY = window.minY
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: originX + x * scaleX, y: originY + y * scaleY)
        }
        func fontSize(_ value: CGFloat) -> CGFloat { max(8, value * contentScale) }

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath(roundedRect: window, xRadius: cornerRadius, yRadius: cornerRadius)
        NSColor.white.setFill()
        outline.fill()
        outline.lineWidth = windowOutlineWidth
        NSColor.black.setStroke()
        outline.stroke()

        let titleBarY = window.maxY - titleHeight
        let titleLine = NSBezierPath()
        titleLine.move(to: NSPoint(x: window.minX, y: titleBarY))
        titleLine.line(to: NSPoint(x: window.maxX, y: titleBarY))
        titleLine.lineWidth = 2
        titleLine.stroke()
        drawText("Codex Board", at: NSPoint(x: originX + 18 * scaleX, y: titleBarY + 7 * titleScale), size: max(12, 21 * titleScale), weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 31 * titleScale, y: titleBarY + 6 * titleScale), scale: titleScale)

        let bar: NSRect
        let resetText = usage.resetText.unicodeScalars.allSatisfy(\.isASCII) ? usage.resetText : "RESET SOON"
        if usesCompactLayout {
            drawFittedText(
                "REMAINING",
                at: point(18, 136),
                maxWidth: 104 * scaleX,
                size: fontSize(22),
                weight: .bold
            )
            drawFittedText(
                "USED",
                at: point(126, 136),
                maxWidth: 76 * scaleX,
                size: fontSize(20),
                weight: .bold
            )
            drawFittedText(
                usage.displayRemaining,
                at: point(18, 88),
                maxWidth: 104 * scaleX,
                size: max(26, fontSize(40)),
                weight: .bold
            )
            drawFittedText(
                usage.displayUsed,
                at: point(126, 88),
                maxWidth: 76 * scaleX,
                size: max(24, fontSize(36)),
                weight: .bold
            )
            bar = NSRect(x: point(18, 53).x, y: point(18, 53).y, width: 184 * scaleX, height: max(14, 18 * scaleY))
            drawFittedText(
                resetText.uppercased(),
                at: point(18, 18),
                maxWidth: 184 * scaleX,
                size: fontSize(18),
                weight: .regular
            )
        } else {
            drawText("REMAINING", at: point(18, 190), size: fontSize(30), weight: .regular)
            drawFittedText(
                usage.displayRemaining,
                at: point(18, 112),
                maxWidth: 150 * scaleX,
                size: max(30, fontSize(76)),
                weight: .bold
            )
            bar = NSRect(x: point(190, 119).x, y: point(190, 119).y, width: 214 * scaleX, height: max(16, 26 * scaleY))
            drawFittedText(
                "USED  \(usage.displayUsed)",
                at: NSPoint(x: bar.minX, y: bar.maxY + 8 * scaleY),
                maxWidth: bar.width,
                size: fontSize(26),
                weight: .bold
            )
            drawFittedText(
                resetText.uppercased(),
                at: NSPoint(x: bar.minX, y: bar.minY - 42 * scaleY),
                maxWidth: bar.width,
                size: fontSize(24),
                weight: .regular
            )
        }

        let remaining = max(0, min(100, usage.remainingPercent ?? 0))
        if remaining > 0 {
            let inset = max(1, 3 * contentScale)
            let fill = NSRect(x: bar.minX + inset, y: bar.minY + inset, width: (bar.width - inset * 2) * CGFloat(remaining) / 100, height: max(1, bar.height - inset * 2))
            NSColor.black.setFill()
            fill.fill()
        }
        let barOutline = NSBezierPath(rect: bar)
        barOutline.lineWidth = windowOutlineWidth
        barOutline.stroke()

    }

    private static func drawWeatherWindow(
        weather: WeatherSnapshot,
        shape: DisplayShape,
        window: NSRect,
        orientation: DisplayOrientation
    ) {
        let titleHeight = windowTitleHeight
        let isSquare = shape == .square || abs(window.width - window.height) <= max(8, min(window.width, window.height) * 0.08)
        let isLandscape = orientation == .landscape
        let baseWidth: CGFloat = isSquare ? 240 : 404
        let bodyHeight: CGFloat = isSquare ? (isLandscape ? 176 : 168) : (isLandscape ? 138 : 108)
        let scaleX = window.width / baseWidth
        let scaleY = max(0.1, (window.height - titleHeight) / bodyHeight)
        let contentScale = min(scaleX, scaleY)
        let titleScale = min(1, scaleX)
        let originX = window.minX
        let originY = window.minY
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: originX + x * scaleX, y: originY + y * scaleY)
        }
        func fontSize(_ value: CGFloat) -> CGFloat { max(8, value * contentScale) }

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath(roundedRect: window, xRadius: cornerRadius, yRadius: cornerRadius)
        NSColor.white.setFill()
        outline.fill()
        outline.lineWidth = windowOutlineWidth
        NSColor.black.setStroke()
        outline.stroke()

        let titleBarY = window.maxY - titleHeight
        let titleLine = NSBezierPath()
        titleLine.move(to: NSPoint(x: window.minX, y: titleBarY))
        titleLine.line(to: NSPoint(x: window.maxX, y: titleBarY))
        titleLine.lineWidth = 2
        titleLine.stroke()
        drawText("Weather", at: NSPoint(x: originX + 18 * scaleX, y: titleBarY + 7 * titleScale), size: max(12, 21 * titleScale), weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 31 * titleScale, y: titleBarY + 6 * titleScale), scale: titleScale)

        if isLandscape && isSquare {
            // In a landscape square, keep the address close to the title bar;
            // the condition sits above the temperature so the weather reading
            // is scanned from top to bottom before the icon/range row.
            drawFittedText(
                weather.locationName.uppercased(),
                at: point(18, 151),
                maxWidth: max(120, window.width - 36 * scaleX),
                size: fontSize(24),
                weight: .bold
            )
            drawFittedText(
                weather.condition.uppercased(),
                at: point(124, 122),
                maxWidth: max(80, 112 * scaleX),
                size: fontSize(26),
                weight: .bold
            )
            let temperatureFontSize = max(34, fontSize(82))
            let temperaturePoint = point(124, 42)
            let iconSize = 96 * contentScale
            let temperatureCenterY = temperaturePoint.y + temperatureFontSize * 0.5
            drawWeatherIcon(
                weatherCode: weather.weatherCode,
                at: NSPoint(x: point(17, 0).x, y: temperatureCenterY - iconSize * 0.5),
                size: iconSize
            )
            drawFittedText(
                weather.temperatureText,
                at: temperaturePoint,
                maxWidth: max(72, 100 * scaleX),
                size: temperatureFontSize,
                weight: .bold
            )
            drawFittedText(
                weather.rangeText,
                at: point(124, 17),
                maxWidth: max(72, min(112 * scaleX, window.maxX - point(124, 17).x - 12 * scaleX)),
                size: fontSize(18),
                weight: .medium
            )
        } else if isLandscape {
            // Landscape rectangular cards keep the address near the title bar
            // and place a larger condition label directly above the reading.
            drawFittedText(
                weather.locationName.uppercased(),
                at: point(18, 103),
                maxWidth: max(120, 160 * scaleX),
                size: fontSize(24),
                weight: .bold
            )
            drawFittedText(
                weather.condition.uppercased(),
                at: point(210, 91),
                maxWidth: max(80, 104 * scaleX),
                size: fontSize(26),
                weight: .bold
            )
            let temperatureFontSize = max(30, fontSize(70))
            let temperaturePoint = point(210, 26)
            let iconSize = 64 * contentScale
            let temperatureCenterY = temperaturePoint.y + temperatureFontSize * 0.5
            drawWeatherIcon(
                weatherCode: weather.weatherCode,
                at: NSPoint(x: point(132, 0).x, y: temperatureCenterY - iconSize * 0.5),
                size: iconSize
            )
            drawFittedText(
                weather.temperatureText,
                at: temperaturePoint,
                maxWidth: max(72, 82 * scaleX),
                size: temperatureFontSize,
                weight: .bold
            )
            drawFittedText(
                weather.rangeText,
                at: point(286, 30),
                maxWidth: max(72, min(116 * scaleX, window.maxX - point(286, 30).x - 12 * scaleX)),
                size: fontSize(18),
                weight: .medium
            )
        } else if isSquare {
            // Square weather cards give the icon and live temperature the visual priority.
            drawFittedText(
                weather.locationName.uppercased(),
                at: point(18, 140),
                maxWidth: max(80, window.width - 36 * scaleX),
                size: fontSize(21),
                weight: .bold
            )
            let temperatureFontSize = max(34, fontSize(76))
            let temperaturePoint = point(116, 45)
            let iconSize = 82 * contentScale
            let temperatureCenterY = temperaturePoint.y + temperatureFontSize * 0.5
            drawWeatherIcon(
                weatherCode: weather.weatherCode,
                at: NSPoint(x: point(17, 0).x, y: temperatureCenterY - iconSize * 0.5),
                size: iconSize
            )
            drawFittedText(
                weather.temperatureText,
                at: temperaturePoint,
                maxWidth: max(70, window.width - point(116, 45).x + originX - 16 * scaleX),
                size: temperatureFontSize,
                weight: .bold
            )
            drawFittedText(
                weather.condition.uppercased(),
                at: point(116, 102),
                maxWidth: max(72, window.width - point(116, 102).x + originX - 16 * scaleX),
                size: fontSize(24),
                weight: .regular
            )
            drawFittedText(
                weather.rangeText,
                at: point(116, 22),
                maxWidth: max(72, window.width - point(116, 22).x + originX - 16 * scaleX),
                size: fontSize(20),
                weight: .medium
            )
        } else {
            // Rectangular cards stay compact: the icon and temperature sit in one readable row.
            drawFittedText(
                weather.locationName.uppercased(),
                at: point(18, 78),
                maxWidth: max(72, window.width * 0.28),
                size: fontSize(21),
                weight: .bold
            )
            let temperatureFontSize = max(28, fontSize(64))
            let temperaturePoint = point(94, 22)
            let iconSize = 58 * contentScale
            let temperatureCenterY = temperaturePoint.y + temperatureFontSize * 0.5
            drawWeatherIcon(
                weatherCode: weather.weatherCode,
                at: NSPoint(x: point(18, 0).x, y: temperatureCenterY - iconSize * 0.5),
                size: iconSize
            )
            drawFittedText(
                weather.temperatureText,
                at: temperaturePoint,
                maxWidth: max(72, window.width * 0.34),
                size: temperatureFontSize,
                weight: .bold
            )
            drawFittedText(
                weather.condition.uppercased(),
                at: point(94, 76),
                maxWidth: max(72, window.width * 0.40),
                size: fontSize(24),
                weight: .regular
            )
            drawFittedText(
                weather.rangeText,
                at: point(274, 29),
                maxWidth: max(70, window.width * 0.28),
                size: fontSize(20),
                weight: .medium
            )
        }

    }

    private static func drawTodoWindow(
        text: String,
        shape: DisplayShape,
        window: NSRect,
        orientation: DisplayOrientation
    ) {
        let isSquare = shape == .square || abs(window.width - window.height) <= max(8, min(window.width, window.height) * 0.08)
        let isPortrait = !isSquare && window.height > window.width * 1.15
        let isLandscapeRectangle = orientation == .landscape && !isSquare
        // A two-column card needs enough room for a checkbox, a readable task
        // label, and a gap between columns. The decision is based on the
        // actual scaled column width, so custom window sizes adapt naturally.
        let twoColumnBaseTextWidth: CGFloat = ((404 - 36 - 18) / 2) - 22
        let twoColumnTextWidth = twoColumnBaseTextWidth * (window.width / 404)
        let usesTwoColumnLayout = isLandscapeRectangle && twoColumnTextWidth >= 132
        let isNarrowLandscapeRectangle = isLandscapeRectangle && !usesTwoColumnLayout
        let usesNarrowLayout = isSquare || isPortrait || isNarrowLandscapeRectangle
        let baseWidth: CGFloat = usesNarrowLayout ? 220 : 404
        let bodyHeight: CGFloat = (isPortrait || isNarrowLandscapeRectangle) ? 220 : (isSquare ? 140 : 138)
        let titleHeight = windowTitleHeight
        let scaleX = window.width / baseWidth
        let scaleY = max(0.1, (window.height - titleHeight) / bodyHeight)
        let contentScale = min(scaleX, scaleY)
        let titleScale = min(1, scaleX)
        let originX = window.minX
        let originY = window.minY
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: originX + x * scaleX, y: originY + y * scaleY)
        }
        func fontSize(_ value: CGFloat) -> CGFloat { max(8, value * contentScale) }

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath(roundedRect: window, xRadius: cornerRadius, yRadius: cornerRadius)
        NSColor.white.setFill()
        outline.fill()
        outline.lineWidth = windowOutlineWidth
        NSColor.black.setStroke()
        outline.stroke()

        let titleBarY = window.maxY - titleHeight
        let titleLine = NSBezierPath()
        titleLine.move(to: NSPoint(x: window.minX, y: titleBarY))
        titleLine.line(to: NSPoint(x: window.maxX, y: titleBarY))
        titleLine.lineWidth = 2
        titleLine.stroke()
        drawText("Todo", at: NSPoint(x: originX + 18 * scaleX, y: titleBarY + 7 * titleScale), size: max(12, 21 * titleScale), weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 31 * titleScale, y: titleBarY + 6 * titleScale), scale: titleScale)

        let lines = text
            .split(whereSeparator: \.isNewline)
            .map(String.init)
        let firstLineY: CGFloat = (isPortrait || isNarrowLandscapeRectangle) ? 190 : (isSquare ? 115 : 115)
        let lineSpacing: CGFloat = (isPortrait || isNarrowLandscapeRectangle) ? 22 : 20
        let todoFontSize = fontSize(usesTwoColumnLayout ? 18 : 21)
        let lineMaxWidth: CGFloat
        let maximumLines: Int
        if usesTwoColumnLayout {
            let columnWidth = (baseWidth - 36 - 18) / 2
            lineMaxWidth = columnWidth - 22
            maximumLines = 8
        } else {
            lineMaxWidth = baseWidth - 62
            maximumLines = usesNarrowLayout ? 8 : 5
        }
        let taskLines: [TodoRenderLine]
        if usesTwoColumnLayout {
            // A horizontal two-column card treats each source line as one
            // task. Long tasks are clipped by drawFixedSizeText instead of
            // wrapping into a continuation row, keeping both columns tidy.
            taskLines = (lines.isEmpty ? ["ADD A TASK"] : lines)
                .prefix(maximumLines)
                .map { TodoRenderLine(text: $0.isEmpty ? " " : $0, startsTask: true) }
        } else {
            taskLines = todoRenderLines(
                lines: lines.isEmpty ? ["ADD A TASK"] : lines,
                fontSize: todoFontSize,
                maxWidth: max(1, lineMaxWidth * scaleX),
                maxLines: maximumLines
            )
        }

        if usesTwoColumnLayout {
            let splitIndex = max(1, min(taskLines.count, (taskLines.count + 1) / 2))
            let columns: [ArraySlice<TodoRenderLine>] = [
                taskLines[..<splitIndex],
                taskLines[splitIndex...]
            ]
            let columnStarts: [CGFloat] = [18, 211]
            for (columnIndex, columnLines) in columns.enumerated() {
                for (rowIndex, line) in columnLines.enumerated() {
                    let y = firstLineY - CGFloat(rowIndex) * lineSpacing
                    let columnX = columnStarts[columnIndex]
                    if line.startsTask {
                        drawCheckbox(at: point(columnX, y + 1), size: 13 * contentScale)
                    }
                    drawFixedSizeText(
                        line.text,
                        at: point(columnX + 22, y),
                        maxWidth: max(1, lineMaxWidth * scaleX),
                        size: todoFontSize,
                        weight: .semibold
                    )
                }
            }
        } else {
            let continuationSpacing = max(12, lineSpacing - 4)
            var y = firstLineY
            for (index, line) in taskLines.enumerated() {
                if line.startsTask {
                    drawCheckbox(at: point(18, y + 1), size: 13 * contentScale)
                }
                drawFixedSizeText(
                    line.text,
                    at: point(40, y),
                    maxWidth: max(1, lineMaxWidth * scaleX),
                    size: todoFontSize,
                    weight: .semibold
                )
                if index + 1 < taskLines.count {
                    let nextSpacing = taskLines[index + 1].startsTask ? lineSpacing : continuationSpacing
                    y -= nextSpacing
                }
            }
        }

    }

    private static func drawWeekWindow(updatedAt: Date, window: NSRect) {
        let baseWidth: CGFloat = 404
        let bodyHeight: CGFloat = 178
        let titleHeight = windowTitleHeight
        let scaleX = window.width / baseWidth
        let scaleY = max(0.1, (window.height - titleHeight) / bodyHeight)
        let contentScale = min(scaleX, scaleY)
        let titleScale = min(1, scaleX)
        let originX = window.minX
        let originY = window.minY
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: originX + x * scaleX, y: originY + y * scaleY)
        }
        func fontSize(_ value: CGFloat) -> CGFloat { max(8, value * contentScale) }

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath(roundedRect: window, xRadius: cornerRadius, yRadius: cornerRadius)
        NSColor.white.setFill()
        outline.fill()
        outline.lineWidth = windowOutlineWidth
        NSColor.black.setStroke()
        outline.stroke()

        let titleBarY = window.maxY - titleHeight
        let titleLine = NSBezierPath()
        titleLine.move(to: NSPoint(x: window.minX, y: titleBarY))
        titleLine.line(to: NSPoint(x: window.maxX, y: titleBarY))
        titleLine.lineWidth = 2
        titleLine.stroke()
        drawText("Week Calendar", at: NSPoint(x: originX + 18 * scaleX, y: titleBarY + 7 * titleScale), size: max(12, 21 * titleScale), weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 31 * titleScale, y: titleBarY + 6 * titleScale), scale: titleScale)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        calendar.firstWeekday = 2 // Monday
        calendar.minimumDaysInFirstWeek = 4
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: updatedAt)?.start ?? updatedAt
        let month = calendar.component(.month, from: updatedAt)
        let day = calendar.component(.day, from: updatedAt)
        drawFittedText("当前为 \(month) 月 \(day) 日", at: point(18, 143), maxWidth: window.width - 36 * scaleX, size: fontSize(26), weight: .bold)

        let labels = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
        let gridX: CGFloat = 18
        let gridY: CGFloat = 40
        let gridWidth: CGFloat = 368
        let gridHeight: CGFloat = 86
        let cellWidth = gridWidth / 7
        let gridRect = NSRect(
            x: point(gridX, gridY).x,
            y: point(gridX, gridY).y,
            width: gridWidth * scaleX,
            height: gridHeight * scaleY
        )
        let grid = NSBezierPath(rect: gridRect)
        grid.lineWidth = max(1, 2 * contentScale)
        grid.stroke()

        for index in 0..<7 {
            let cellX = gridX + CGFloat(index) * cellWidth
            let cellRect = NSRect(
                x: point(cellX, gridY).x,
                y: point(cellX, gridY).y,
                width: cellWidth * scaleX,
                height: gridHeight * scaleY
            )
            if index > 0 {
                let separator = NSBezierPath()
                separator.move(to: NSPoint(x: cellRect.minX, y: cellRect.minY))
                separator.line(to: NSPoint(x: cellRect.minX, y: cellRect.maxY))
                separator.lineWidth = max(1, contentScale)
                separator.stroke()
            }

            let currentDate = calendar.date(byAdding: .day, value: index, to: weekStart) ?? weekStart
            let dayNumber = calendar.component(.day, from: currentDate)
            if calendar.isDate(currentDate, inSameDayAs: updatedAt) {
                drawDitherFill(in: cellRect.insetBy(dx: 5 * contentScale, dy: 5 * contentScale))
                let todayBox = NSBezierPath(roundedRect: cellRect.insetBy(dx: 3 * contentScale, dy: 3 * contentScale), xRadius: 3 * contentScale, yRadius: 3 * contentScale)
                todayBox.lineWidth = max(2, 3 * contentScale)
                todayBox.stroke()
            }

            drawCenteredText(
                labels[index],
                in: NSRect(x: cellRect.minX, y: cellRect.maxY - 31 * scaleY, width: cellRect.width, height: 24 * scaleY),
                size: fontSize(20),
                weight: .bold
            )
            drawCenteredText(
                "\(dayNumber)",
                in: NSRect(x: cellRect.minX, y: cellRect.minY + 20 * scaleY, width: cellRect.width, height: 34 * scaleY),
                size: fontSize(25),
                weight: .bold
            )
        }

    }

    private static func drawDitherFill(in rect: NSRect) {
        guard rect.width > 2, rect.height > 2 else { return }
        NSColor.black.setFill()
        let step: CGFloat = 3
        var y = rect.minY
        while y < rect.maxY {
            var x = rect.minX
            while x < rect.maxX {
                NSRect(x: x, y: y, width: 1, height: 1).fill()
                x += step
            }
            y += step
        }
    }

    private static func drawUpdateTime(updatedAt: Date) {
        let time = DateFormatter.beijingTime.string(from: updatedAt)
        drawFittedText(
            "UPDATE \(time)",
            at: NSPoint(x: 18, y: 16),
            maxWidth: 150,
            size: 10,
            weight: .regular
        )
    }

    // The rounded, bold silhouettes below are original redraws inspired by
    // the simple weather-warning glyph language at svglogo.top. They stay
    // monochrome so the same artwork remains legible after palette inversion
    // and four-level e-ink quantization.
    private static func drawWeatherIcon(weatherCode: Int?, at point: NSPoint, size: CGFloat) {
        switch weatherCode ?? -1 {
        case 0:
            drawWeatherSun(at: point, size: size)
        case 1, 2:
            drawWeatherSun(at: NSPoint(x: point.x + size * 0.02, y: point.y + size * 0.24), size: size * 0.53)
            drawWeatherCloud(at: NSPoint(x: point.x + size * 0.19, y: point.y), size: size * 0.79)
        case 3:
            drawWeatherCloud(at: point, size: size)
        case 45, 48:
            drawWeatherFog(at: point, size: size)
        case 51...57, 61...67, 80...82:
            drawWeatherCloud(at: point, size: size * 0.94)
            drawWeatherRain(at: point, size: size)
        case 71...77, 85, 86:
            drawWeatherCloud(at: point, size: size * 0.94)
            drawWeatherSnow(at: point, size: size)
        case 95, 96, 99:
            drawWeatherCloud(at: point, size: size * 0.94)
            drawWeatherLightning(at: point, size: size)
        default:
            drawWeatherCloud(at: point, size: size)
        }
    }

    private static func drawWeatherSun(at point: NSPoint, size: CGFloat) {
        guard size > 2 else { return }
        let center = NSPoint(x: point.x + size * 0.50, y: point.y + size * 0.52)
        let radius = size * 0.19
        let disk = NSBezierPath(ovalIn: NSRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        NSColor.black.setFill()
        disk.fill()

        let inner = radius + size * 0.10
        let outer = inner + size * 0.13
        for angle in stride(from: CGFloat(0), to: 360, by: 45) {
            let radians = angle * .pi / 180
            let path = NSBezierPath()
            path.move(to: NSPoint(
                x: center.x + cos(radians) * inner,
                y: center.y + sin(radians) * inner
            ))
            path.line(to: NSPoint(
                x: center.x + cos(radians) * outer,
                y: center.y + sin(radians) * outer
            ))
            drawWeatherStroke(path, lineWidth: max(2.5, size * 0.045))
        }
    }

    private static func drawWeatherCloud(at point: NSPoint, size: CGFloat) {
        guard size > 2 else { return }
        let left = point.x + size * 0.10
        let right = point.x + size * 0.90
        let bottom = point.y + size * 0.20
        let path = NSBezierPath()
        path.move(to: NSPoint(x: left, y: bottom))
        path.line(to: NSPoint(x: right, y: bottom))
        path.curve(
            to: NSPoint(x: point.x + size * 0.84, y: point.y + size * 0.42),
            controlPoint1: NSPoint(x: point.x + size * 0.94, y: point.y + size * 0.24),
            controlPoint2: NSPoint(x: point.x + size * 0.94, y: point.y + size * 0.38)
        )
        path.curve(
            to: NSPoint(x: point.x + size * 0.66, y: point.y + size * 0.53),
            controlPoint1: NSPoint(x: point.x + size * 0.79, y: point.y + size * 0.63),
            controlPoint2: NSPoint(x: point.x + size * 0.72, y: point.y + size * 0.61)
        )
        path.curve(
            to: NSPoint(x: point.x + size * 0.48, y: point.y + size * 0.70),
            controlPoint1: NSPoint(x: point.x + size * 0.60, y: point.y + size * 0.77),
            controlPoint2: NSPoint(x: point.x + size * 0.54, y: point.y + size * 0.74)
        )
        path.curve(
            to: NSPoint(x: point.x + size * 0.29, y: point.y + size * 0.55),
            controlPoint1: NSPoint(x: point.x + size * 0.40, y: point.y + size * 0.70),
            controlPoint2: NSPoint(x: point.x + size * 0.28, y: point.y + size * 0.69)
        )
        path.curve(
            to: NSPoint(x: point.x + size * 0.14, y: point.y + size * 0.39),
            controlPoint1: NSPoint(x: point.x + size * 0.08, y: point.y + size * 0.53),
            controlPoint2: NSPoint(x: point.x + size * 0.07, y: point.y + size * 0.45)
        )
        path.curve(
            to: NSPoint(x: left, y: bottom),
            controlPoint1: NSPoint(x: point.x + size * 0.08, y: point.y + size * 0.28),
            controlPoint2: NSPoint(x: point.x + size * 0.08, y: point.y + size * 0.23)
        )
        path.close()

        NSColor.white.setFill()
        path.fill()
        drawWeatherStroke(path, lineWidth: max(2.5, size * 0.055))
    }

    private static func drawWeatherRain(at point: NSPoint, size: CGFloat) {
        for (fraction, length) in [(CGFloat(0.27), 0.18), (CGFloat(0.50), 0.23), (CGFloat(0.73), 0.18)] {
            let path = NSBezierPath()
            let x = point.x + size * fraction
            let bottom = point.y + size * 0.03
            let top = bottom + size * length
            path.move(to: NSPoint(x: x - size * 0.035, y: bottom))
            path.line(to: NSPoint(x: x + size * 0.035, y: top))
            drawWeatherStroke(path, lineWidth: max(2.5, size * 0.05))
        }
    }

    private static func drawWeatherSnow(at point: NSPoint, size: CGFloat) {
        for fraction in [CGFloat(0.28), CGFloat(0.50), CGFloat(0.72)] {
            drawWeatherSnowflake(
                center: NSPoint(x: point.x + size * fraction, y: point.y + size * 0.12),
                size: size * 0.13
            )
        }
    }

    private static func drawWeatherSnowflake(center: NSPoint, size: CGFloat) {
        let path = NSBezierPath()
        for angle in stride(from: CGFloat(0), to: 180, by: 60) {
            let radians = angle * .pi / 180
            let dx = cos(radians) * size
            let dy = sin(radians) * size
            path.move(to: NSPoint(x: center.x - dx, y: center.y - dy))
            path.line(to: NSPoint(x: center.x + dx, y: center.y + dy))
        }
        drawWeatherStroke(path, lineWidth: max(2, size * 0.26))
    }

    private static func drawWeatherLightning(at point: NSPoint, size: CGFloat) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: point.x + size * 0.54, y: point.y + size * 0.29))
        path.line(to: NSPoint(x: point.x + size * 0.39, y: point.y + size * 0.29))
        path.line(to: NSPoint(x: point.x + size * 0.57, y: point.y + size * 0.02))
        path.line(to: NSPoint(x: point.x + size * 0.48, y: point.y + size * 0.36))
        path.line(to: NSPoint(x: point.x + size * 0.65, y: point.y + size * 0.36))
        path.close()
        NSColor.black.setFill()
        path.fill()
    }

    private static func drawWeatherFog(at point: NSPoint, size: CGFloat) {
        let lines: [(CGFloat, CGFloat, CGFloat)] = [
            (0.15, 0.86, 0.72),
            (0.25, 0.68, 0.50),
            (0.35, 0.82, 0.28)
        ]
        for (start, end, height) in lines {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: point.x + size * start, y: point.y + size * height))
            path.line(to: NSPoint(x: point.x + size * end, y: point.y + size * height))
            drawWeatherStroke(path, lineWidth: max(3, size * 0.07))
        }
    }

    private static func drawWeatherStroke(_ path: NSBezierPath, lineWidth: CGFloat) {
        path.lineWidth = lineWidth
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        NSColor.black.setStroke()
        path.stroke()
    }

    private static func drawPixelPattern(_ pattern: [String], at point: NSPoint, size: CGFloat, color: NSColor = .black) {
        guard !pattern.isEmpty, size > 1 else { return }
        let columns = max(1, pattern.map(\.count).max() ?? 1)
        let rows = pattern.count
        let unit = size / CGFloat(max(columns, rows))
        let xOffset = (size - CGFloat(columns) * unit) / 2
        let yOffset = (size - CGFloat(rows) * unit) / 2
        color.setFill()

        for (row, line) in pattern.enumerated() {
            for (column, character) in line.enumerated() where character == "#" {
                let x = point.x + xOffset + CGFloat(column) * unit
                let y = point.y + yOffset + CGFloat(rows - row - 1) * unit
                NSRect(x: x, y: y, width: ceil(unit), height: ceil(unit)).fill()
            }
        }
    }

    private static func drawPet(frame: NSImage?, canvasWidth: Int, canvasHeight: Int) {
        let rect = petRect(frame: frame, canvasWidth: canvasWidth, canvasHeight: canvasHeight)

        if let frame {
            let previousInterpolation = NSGraphicsContext.current?.imageInterpolation
            NSGraphicsContext.current?.imageInterpolation = .high
            frame.draw(
                in: rect,
                from: NSRect(origin: .zero, size: frame.size),
                operation: .sourceOver,
                fraction: 1
            )
            NSGraphicsContext.current?.imageInterpolation = previousInterpolation ?? .none
        } else {
            drawFallbackPet(at: rect.origin, size: rect.height)
        }
    }

    private static func petRect(frame: NSImage?, canvasWidth: Int, canvasHeight: Int) -> NSRect {
        let height = min(108, max(78, CGFloat(canvasHeight) * 0.18))
        let aspectRatio = frame.map { $0.size.width / max(1, $0.size.height) } ?? (192 / 208)
        let width = height * aspectRatio
        return NSRect(
            x: CGFloat(canvasWidth) - width - 22,
            y: 24,
            width: width,
            height: height
        )
    }

    private static func makePetMask(frame: NSImage?, canvasWidth: Int, canvasHeight: Int) -> NSBitmapImageRep? {
        guard let mask = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: canvasWidth,
            pixelsHigh: canvasHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: canvasWidth * 4,
            bitsPerPixel: 32
        ), let graphics = NSGraphicsContext(bitmapImageRep: mask) else {
            return nil
        }

        graphics.shouldAntialias = false
        graphics.imageInterpolation = .high
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = graphics
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight).fill()
        drawPet(frame: frame, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        graphics.flushGraphics()
        NSGraphicsContext.current = previous
        return mask
    }

    private static func capturePetPixels(
        from rep: NSBitmapImageRep,
        mask: NSBitmapImageRep,
        frame: NSImage?,
        visibleWindows: [DisplayWindow],
        canvasWidth: Int,
        canvasHeight: Int
    ) -> [PetPixel] {
        let pet = petRect(frame: frame, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        let windowPaths = visibleWindows.map { windowFillPath(for: $0.frame, canvasHeight: canvasHeight) }
        let minX = max(0, Int(floor(pet.minX)))
        let maxX = min(canvasWidth - 1, Int(ceil(pet.maxX)) - 1)
        // NSBitmapImageRep pixel coordinates are top-down while AppKit drawing
        // coordinates are bottom-up. Convert the pet's drawing rect before
        // sampling the mask and the rendered grayscale pixels.
        let minY = max(0, canvasHeight - Int(ceil(pet.maxY)))
        let maxY = min(canvasHeight - 1, canvasHeight - Int(floor(pet.minY)) - 1)
        guard minX <= maxX, minY <= maxY else { return [] }

        var result: [PetPixel] = []
        result.reserveCapacity((maxX - minX + 1) * (maxY - minY + 1) / 3)
        var maskComponents = [Int](repeating: 0, count: 4)
        var normalComponents = [Int](repeating: 0, count: 1)

        for y in minY...maxY {
            for x in minX...maxX {
                mask.getPixel(&maskComponents, atX: x, y: y)
                guard maskComponents.last ?? 0 > 0 else { continue }
                let drawingY = CGFloat(canvasHeight - 1 - y)
                let point = NSPoint(x: CGFloat(x) + 0.5, y: drawingY + 0.5)
                guard !windowPaths.contains(where: { $0.contains(point) }) else { continue }
                rep.getPixel(&normalComponents, atX: x, y: y)
                result.append(PetPixel(x: x, y: y, normalValue: normalComponents[0]))
            }
        }
        return result
    }

    private static func restorePetPixels(_ pixels: [PetPixel], in rep: NSBitmapImageRep) {
        guard !pixels.isEmpty else { return }
        var components = [Int](repeating: 0, count: 1)
        for pixel in pixels {
            components[0] = pixel.normalValue
            rep.setPixel(&components, atX: pixel.x, y: pixel.y)
        }
    }

    private static func windowFillPath(for frame: DisplayFrame, canvasHeight: Int) -> NSBezierPath {
        let rect = nsRect(for: frame, canvasHeight: canvasHeight)
        let cornerRadius = min(12, min(rect.width, rect.height) * 0.08)
        return NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
    }

    private static func drawFallbackPet(at point: NSPoint, size: CGFloat) {
        drawPixelPattern([
            "    ###      ###   ",
            "   #####    #####  ",
            "  ################  ",
            " ################## ",
            " ##  ##########  ## ",
            " ##  ##  ##  ##  ## ",
            " ################## ",
            "  ####  ####  ####  ",
            "   ################  ",
            "    ##############   ",
            "    ###  ####  ###   ",
            "    ###  ####  ###   ",
            "   ###   ####   ###  ",
            "  ###    ####    ##  "
        ], at: point, size: size)
    }

    private static func drawCloseBox(at point: NSPoint, scale: CGFloat = 1) {
        let side = max(14, 22 * scale)
        let lineWidth = max(1, 2 * scale)
        let box = NSBezierPath(rect: NSRect(x: point.x, y: point.y, width: side, height: side))
        box.lineWidth = lineWidth
        box.stroke()
        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: point.x + side * 0.23, y: point.y + side * 0.23))
        cross.line(to: NSPoint(x: point.x + side * 0.77, y: point.y + side * 0.77))
        cross.move(to: NSPoint(x: point.x + side * 0.77, y: point.y + side * 0.23))
        cross.line(to: NSPoint(x: point.x + side * 0.23, y: point.y + side * 0.77))
        cross.lineWidth = lineWidth
        cross.stroke()
    }

    private static func drawMenuLogo(_ logo: String, at point: NSPoint) {
        let font = NSFont(name: "Apple Symbols", size: 30) ?? NSFont.systemFont(ofSize: 30, weight: .bold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black
        ]
        let value = logo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "•" : logo
        (value as NSString).draw(at: point, withAttributes: attributes)
    }

    private static func drawText(_ text: String, at point: NSPoint, size: CGFloat, weight: NSFont.Weight) {
        let font = NSFont.monospacedSystemFont(ofSize: size, weight: weight)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black
        ]
        (text as NSString).draw(at: point, withAttributes: attributes)
    }

    private static func drawFittedText(_ text: String, at point: NSPoint, maxWidth: CGFloat, size: CGFloat, weight: NSFont.Weight) {
        guard maxWidth > 0 else { return }
        var fontSize = max(8, size)
        var font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: weight)
        var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        var value = text

        while (value as NSString).size(withAttributes: attributes).width > maxWidth, fontSize > 8 {
            fontSize -= 1
            font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: weight)
            attributes[.font] = font
        }

        while value.count > 1 && (value as NSString).size(withAttributes: attributes).width > maxWidth {
            value.removeLast()
        }
        (value as NSString).draw(at: point, withAttributes: attributes)
    }

    private static func todoRenderLines(
        lines: [String],
        fontSize: CGFloat,
        maxWidth: CGFloat,
        maxLines: Int
    ) -> [TodoRenderLine] {
        guard maxWidth > 0, maxLines > 0 else { return [] }
        let font = NSFont.monospacedSystemFont(ofSize: max(8, fontSize), weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        var result: [TodoRenderLine] = []

        for rawLine in lines {
            let line = rawLine.isEmpty ? " " : rawLine
            var current = ""
            var startsTask = true

            for character in line {
                let candidate = current + String(character)
                if !current.isEmpty && (candidate as NSString).size(withAttributes: attributes).width > maxWidth {
                    result.append(TodoRenderLine(text: current, startsTask: startsTask))
                    if result.count >= maxLines { return result }
                    current = String(character)
                    startsTask = false
                } else {
                    current = candidate
                }
            }

            if !current.isEmpty {
                result.append(TodoRenderLine(text: current, startsTask: startsTask))
                if result.count >= maxLines { return result }
            }
        }

        return result.isEmpty ? [TodoRenderLine(text: "ADD A TASK", startsTask: true)] : result
    }

    private static func drawFixedSizeText(_ text: String, at point: NSPoint, maxWidth: CGFloat, size: CGFloat, weight: NSFont.Weight) {
        guard maxWidth > 0 else { return }
        let font = NSFont.monospacedSystemFont(ofSize: max(8, size), weight: weight)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        var value = text
        while value.count > 1 && (value as NSString).size(withAttributes: attributes).width > maxWidth {
            value.removeLast()
        }
        (value as NSString).draw(at: point, withAttributes: attributes)
    }

    private static func drawCheckbox(at point: NSPoint, size: CGFloat) {
        let side = max(8, size)
        let box = NSBezierPath(rect: NSRect(x: point.x, y: point.y, width: side, height: side))
        box.lineWidth = max(1, size * 0.16)
        box.stroke()
    }

    private static func drawCenteredText(_ text: String, in rect: NSRect, size: CGFloat, weight: NSFont.Weight) {
        let font = NSFont.monospacedSystemFont(ofSize: size, weight: weight)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        let bounds = (text as NSString).size(withAttributes: attributes)
        (text as NSString).draw(
            at: NSPoint(x: rect.midX - bounds.width / 2, y: rect.midY - bounds.height / 2),
            withAttributes: attributes
        )
    }

    private static func quantizeFourLevels(_ rep: NSBitmapImageRep, canvasWidth: Int, canvasHeight: Int) {
        guard let bytes = rep.bitmapData else { return }
        for index in 0..<(canvasWidth * canvasHeight) {
            // Map every rendered pixel to the four shades supported by X3/AirPage.
            let level = min(3, (Int(bytes[index]) + 42) / 85)
            bytes[index] = UInt8(level * 85)
        }
    }

    private static func invertFourLevels(_ rep: NSBitmapImageRep, canvasWidth: Int, canvasHeight: Int) {
        guard let bytes = rep.bitmapData else { return }
        for index in 0..<(canvasWidth * canvasHeight) {
            bytes[index] = 255 - bytes[index]
        }
    }

    private static func physicalPixels(
        from logicalPixels: Data,
        canvasWidth: Int,
        canvasHeight: Int,
        orientation: DisplayOrientation
    ) -> Data {
        guard orientation == .landscape else { return logicalPixels }

        // AirPage/X3 receives a portrait 528×792 bitmap. Rotate the logical
        // landscape canvas clockwise into that physical pixel buffer so the
        // device can be held horizontally without letterboxing the image.
        var physicalPixels = Data(repeating: 255, count: width * height)
        logicalPixels.withUnsafeBytes { sourceRaw in
            physicalPixels.withUnsafeMutableBytes { destinationRaw in
                guard let source = sourceRaw.baseAddress?.assumingMemoryBound(to: UInt8.self),
                      let destination = destinationRaw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
                for sourceY in 0..<canvasHeight {
                    for sourceX in 0..<canvasWidth {
                        let destinationX = canvasHeight - 1 - sourceY
                        let destinationY = sourceX
                        destination[destinationY * width + destinationX] = source[sourceY * canvasWidth + sourceX]
                    }
                }
            }
        }
        return physicalPixels
    }

    private static func makeBMP2(pixels: Data, width: Int, height: Int) -> Data {
        // A 2bpp BMP packs four pixels into each byte, MSB first. X3's
        // AirPage renderer accepts this native four-entry grayscale palette.
        let rowStride = ((width * 2 + 31) / 32) * 4
        let paletteSize = 4 * 4
        let pixelOffset = 14 + 40 + paletteSize
        let fileSize = pixelOffset + rowStride * height
        var data = Data(capacity: fileSize)

        func u16(_ value: Int) { data.append(UInt8(value & 0xff)); data.append(UInt8((value >> 8) & 0xff)) }
        func u32(_ value: Int) {
            data.append(UInt8(value & 0xff)); data.append(UInt8((value >> 8) & 0xff))
            data.append(UInt8((value >> 16) & 0xff)); data.append(UInt8((value >> 24) & 0xff))
        }
        u16(0x4d42); u32(fileSize); u16(0); u16(0); u32(pixelOffset)
        u32(40); u32(width); u32(height); u16(1); u16(2); u32(0); u32(rowStride * height); u32(2835); u32(2835); u32(4); u32(4)
        for shade in [0, 85, 170, 255] {
            data.append(UInt8(shade)); data.append(UInt8(shade)); data.append(UInt8(shade)); data.append(0)
        }
        pixels.withUnsafeBytes { raw in
            guard let base = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            for outputRow in 0..<height {
                // BMP stores scanlines bottom-up. NSBitmapImageRep's data is top-down for this bitmap.
                let sourceRow = height - outputRow - 1
                var packed: UInt8 = 0
                for column in 0..<width {
                    let shade = base[sourceRow * width + column]
                    let level = min(3, Int(shade) / 85)
                    packed |= UInt8(level << (6 - ((column & 3) * 2)))
                    if (column & 3) == 3 {
                        data.append(packed)
                        packed = 0
                    }
                }
                if (width & 3) != 0 { data.append(packed) }
                let packedRowBytes = (width + 3) / 4
                for _ in packedRowBytes..<rowStride { data.append(0) }
            }
        }
        return data
    }
}

private extension DateFormatter {
    static let beijingDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static let beijingTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}
