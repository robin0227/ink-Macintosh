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
        homeAssistant: HomeAssistantSnapshot = .mock(),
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

        // The System 7 desktop lives on the rendered X3 canvas, not inside
        // the macOS configuration UI. Window renderers fill their own cards
        // with white, so the dots remain visible only on the desktop area.
        drawSystem7DesktopPattern(canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        // The menu bar paints a white strip across the top. Draw the outer
        // frame after it so the top edge remains visible and fully encloses
        // the menu bar, just like the physical display bezel.
        drawMenuBar(logo: menuLogo, text: menuText, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        drawOuterFrame(canvasWidth: canvasWidth, canvasHeight: canvasHeight)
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
            case .homeAssistant:
                drawHomeAssistantWindow(snapshot: homeAssistant, shape: window.shape, window: rect, orientation: layout.orientation)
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
        let frame = NSBezierPath.continuousRoundedRect(NSRect(x: 2.5, y: 2.5, width: CGFloat(canvasWidth - 5), height: CGFloat(canvasHeight - 5)), cornerRadius: 13)
        frame.lineWidth = 4
        NSColor.black.setStroke()
        frame.stroke()
    }

    private static func drawMenuBar(logo: String, text: String, canvasWidth: Int, canvasHeight: Int) {
        let y = CGFloat(canvasHeight - 42)
        NSColor.white.setFill()
        NSRect(x: 0, y: y, width: CGFloat(canvasWidth), height: 42).fill()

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

    private static func drawSystem7DesktopPattern(canvasWidth: Int, canvasHeight: Int) {
        // One-pixel black dots on a four-pixel grid produce a restrained
        // classic Macintosh dither after the renderer quantizes to 2 bpp.
        NSColor.black.setFill()
        let spacing: CGFloat = 4
        let dotSize: CGFloat = 1
        var y: CGFloat = 0

        while y < CGFloat(canvasHeight) {
            var x: CGFloat = 0
            while x < CGFloat(canvasWidth) {
                NSRect(x: x, y: y, width: dotSize, height: dotSize).fill()
                x += spacing
            }
            y += spacing
        }
    }

    private static func drawCodexWindow(usage: UsageSnapshot, window: NSRect) {
        let isCompact = window.width < 360
        let titleHeight = windowTitleHeight
        let originX = window.minX

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath.continuousRoundedRect(window, cornerRadius: cornerRadius)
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
        drawText("Codex Board", at: NSPoint(x: originX + 16, y: titleBarY + 7), size: 20, weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 28, y: titleBarY + 7))

        let contentRect = NSRect(
            x: window.minX + 16,
            y: window.minY + 12,
            width: window.width - 32,
            height: window.height - titleHeight - 20
        )
        let resetText = usage.resetText.unicodeScalars.allSatisfy(\.isASCII) ? usage.resetText : "RESET SOON"
        let remaining = max(0, min(100, usage.remainingPercent ?? 0))
        let bar: NSRect

        if isCompact {
            let rowHeight = contentRect.height / 4
            drawFittedText(
                "REMAINING: \(usage.displayRemaining)",
                at: NSPoint(x: contentRect.minX, y: contentRect.maxY - rowHeight * 0.9),
                maxWidth: contentRect.width,
                size: min(24, max(16, rowHeight * 0.8)),
                weight: .bold
            )
            let barH = min(22, max(14, rowHeight * 0.65))
            bar = NSRect(x: contentRect.minX, y: contentRect.maxY - rowHeight * 2.1, width: contentRect.width, height: barH)
            drawFittedText(
                "USED  \(usage.displayUsed)",
                at: NSPoint(x: contentRect.minX, y: contentRect.maxY - rowHeight * 3.1),
                maxWidth: contentRect.width,
                size: min(20, max(14, rowHeight * 0.65)),
                weight: .bold
            )
            drawFittedText(
                resetText.uppercased(),
                at: NSPoint(x: contentRect.minX, y: contentRect.minY + 2),
                maxWidth: contentRect.width,
                size: min(17, max(12, rowHeight * 0.55)),
                weight: .regular
            )
        } else {
            let leftWidth = contentRect.width * 0.38
            drawText("REMAINING", at: NSPoint(x: contentRect.minX, y: contentRect.maxY - 28), size: min(24, contentRect.height * 0.18), weight: .regular)
            let bigTempFont = min(68, max(36, contentRect.height * 0.44))
            drawFittedText(
                usage.displayRemaining,
                at: NSPoint(x: contentRect.minX, y: contentRect.minY + 12),
                maxWidth: leftWidth,
                size: bigTempFont,
                weight: .bold
            )
            let rightX = contentRect.minX + leftWidth + 14
            let rightWidth = contentRect.width - leftWidth - 14
            let barH = min(26, max(16, contentRect.height * 0.18))
            let barY = contentRect.minY + contentRect.height * 0.38
            bar = NSRect(x: rightX, y: barY, width: rightWidth, height: barH)
            drawFittedText(
                "USED  \(usage.displayUsed)",
                at: NSPoint(x: rightX, y: bar.maxY + 8),
                maxWidth: rightWidth,
                size: min(24, contentRect.height * 0.18),
                weight: .bold
            )
            drawFittedText(
                resetText.uppercased(),
                at: NSPoint(x: rightX, y: max(contentRect.minY + 2, bar.minY - 24)),
                maxWidth: rightWidth,
                size: min(20, contentRect.height * 0.15),
                weight: .regular
            )
        }

        if remaining > 0 {
            let inset: CGFloat = 2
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
        let originX = window.minX

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath.continuousRoundedRect(window, cornerRadius: cornerRadius)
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
        drawText("Weather", at: NSPoint(x: originX + 16, y: titleBarY + 7), size: 20, weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 28, y: titleBarY + 7))

        let contentRect = NSRect(
            x: window.minX + 16,
            y: window.minY + 10,
            width: window.width - 32,
            height: window.height - titleHeight - 18
        )
        let headline = weather.condition.isEmpty
            ? weather.locationName.uppercased()
            : "\(weather.locationName.uppercased()) · \(weather.condition)"
        let isCompact = window.width < 360

        if isCompact {
            let topY = contentRect.maxY - 24
            drawFittedText(
                headline,
                at: NSPoint(x: contentRect.minX, y: topY),
                maxWidth: contentRect.width,
                size: min(20, max(15, contentRect.width * 0.085)),
                weight: .bold
            )
            let iconSize = min(64, max(42, contentRect.height * 0.32))
            let midY = contentRect.minY + (contentRect.height - 24) * 0.44
            drawWeatherIcon(
                weatherCode: weather.weatherCode,
                at: NSPoint(x: contentRect.minX, y: midY - iconSize * 0.1),
                size: iconSize
            )
            let tempX = contentRect.minX + iconSize + 10
            let tempFont = min(52, max(36, contentRect.height * 0.34))
            drawFittedText(
                weather.temperatureText,
                at: NSPoint(x: tempX, y: midY),
                maxWidth: max(60, contentRect.width - iconSize - 12),
                size: tempFont,
                weight: .bold
            )
            drawFittedText(
                weather.rangeText,
                at: NSPoint(x: contentRect.minX, y: contentRect.minY + 4),
                maxWidth: contentRect.width,
                size: min(18, max(14, contentRect.width * 0.08)),
                weight: .medium
            )
        } else {
            drawFittedText(
                headline,
                at: NSPoint(x: contentRect.minX, y: contentRect.maxY - 28),
                maxWidth: contentRect.width,
                size: min(24, max(18, contentRect.height * 0.22)),
                weight: .bold
            )
            let iconSize = min(64, max(44, contentRect.height * 0.52))
            let bottomY = contentRect.minY + 8
            drawWeatherIcon(
                weatherCode: weather.weatherCode,
                at: NSPoint(x: contentRect.minX, y: bottomY),
                size: iconSize
            )
            let tempX = contentRect.minX + iconSize + 12
            let tempFont = min(62, max(40, contentRect.height * 0.52))
            drawFittedText(
                weather.temperatureText,
                at: NSPoint(x: tempX, y: bottomY),
                maxWidth: contentRect.width * 0.35,
                size: tempFont,
                weight: .bold
            )
            let rangeX = max(contentRect.minX + contentRect.width * 0.55, tempX + 110)
            drawFittedText(
                weather.rangeText,
                at: NSPoint(x: rangeX, y: bottomY + 8),
                maxWidth: contentRect.maxX - rangeX,
                size: min(22, max(16, contentRect.height * 0.22)),
                weight: .medium
            )
        }
    }

    private static func drawHomeAssistantWindow(
        snapshot: HomeAssistantSnapshot,
        shape: DisplayShape,
        window: NSRect,
        orientation: DisplayOrientation
    ) {
        let titleHeight = windowTitleHeight
        let originX = window.minX

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath.continuousRoundedRect(window, cornerRadius: cornerRadius)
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

        drawText("Home Assistant", at: NSPoint(x: originX + 16, y: titleBarY + 7), size: 20, weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 28, y: titleBarY + 7))

        let contentRect = NSRect(
            x: window.minX + 16,
            y: window.minY + 10,
            width: window.width - 32,
            height: window.height - titleHeight - 18
        )
        let isCompact = window.width < 340

        if isCompact {
            // Half-width or tall portrait card (e.g. 234 x 250)
            let rowCount: CGFloat = 4
            let rowStep = contentRect.height / rowCount
            let metricFont = min(36, max(24, rowStep * 0.78))
            let labelFont = min(17, max(13, rowStep * 0.40))

            // Row 1: Temperature & Value
            drawFittedText(
                "🌡️ \(snapshot.temperatureName.uppercased())",
                at: NSPoint(x: contentRect.minX, y: contentRect.maxY - rowStep * 0.8),
                maxWidth: contentRect.width,
                size: labelFont,
                weight: .bold
            )
            drawFittedText(
                snapshot.temperatureText,
                at: NSPoint(x: contentRect.minX, y: contentRect.maxY - rowStep * 1.75),
                maxWidth: contentRect.width,
                size: metricFont,
                weight: .bold
            )

            // Row 2: Humidity & Value (IDENTICAL FONT SIZE TO TEMPERATURE!)
            drawFittedText(
                "💧 \(snapshot.humidityName.uppercased())",
                at: NSPoint(x: contentRect.minX, y: contentRect.maxY - rowStep * 2.5),
                maxWidth: contentRect.width,
                size: labelFont,
                weight: .bold
            )
            drawFittedText(
                snapshot.humidityText,
                at: NSPoint(x: contentRect.minX, y: contentRect.maxY - rowStep * 3.45),
                maxWidth: contentRect.width,
                size: metricFont,
                weight: .bold
            )

            // Row 3: Lights (if room at bottom)
            if contentRect.height >= 170 {
                drawFittedText(
                    "💡 照明  \(snapshot.lightsSummary)",
                    at: NSPoint(x: contentRect.minX, y: contentRect.minY + 2),
                    maxWidth: contentRect.width,
                    size: min(15, max(12, rowStep * 0.35)),
                    weight: .medium
                )
            }
        } else {
            // Wide card (e.g. 360 to 744 wide)
            let hasBottomSection = snapshot.totalLightsCount > 0 || !snapshot.items.isEmpty
            let colWidth = (contentRect.width - 24) / 2
            let col1X = contentRect.minX
            let col2X = contentRect.minX + colWidth + 24

            let labelFont = min(20, max(14, contentRect.height * (hasBottomSection ? 0.20 : 0.24)))
            let metricFont = min(52, max(32, contentRect.height * (hasBottomSection ? 0.44 : 0.52)))

            let labelY = hasBottomSection ? (contentRect.maxY - 26) : (contentRect.minY + contentRect.height * 0.60)
            let valY = hasBottomSection ? (contentRect.minY + 34) : (contentRect.minY + 12)

            // Column 1: Temperature
            drawFittedText(
                "🌡️ \(snapshot.temperatureName.uppercased())",
                at: NSPoint(x: col1X, y: labelY),
                maxWidth: colWidth,
                size: labelFont,
                weight: .bold
            )
            drawFittedText(
                snapshot.temperatureText,
                at: NSPoint(x: col1X, y: valY),
                maxWidth: colWidth,
                size: metricFont,
                weight: .bold
            )

            // Column 2: Humidity (EXACT SAME FONT SIZE AND Y POSITION AS TEMPERATURE!)
            drawFittedText(
                "💧 \(snapshot.humidityName.uppercased())",
                at: NSPoint(x: col2X, y: labelY),
                maxWidth: colWidth,
                size: labelFont,
                weight: .bold
            )
            drawFittedText(
                snapshot.humidityText,
                at: NSPoint(x: col2X, y: valY),
                maxWidth: colWidth,
                size: metricFont,
                weight: .bold
            )

            // Bottom Section: Lights / Custom items
            if hasBottomSection {
                let bottomY = contentRect.minY + 4
                if snapshot.totalLightsCount > 0 {
                    drawFittedText(
                        "💡 照明  \(snapshot.lightsSummary)",
                        at: NSPoint(x: col1X, y: bottomY),
                        maxWidth: colWidth,
                        size: min(17, max(13, contentRect.height * 0.16)),
                        weight: .medium
                    )
                }
                if let firstItem = snapshot.items.first {
                    drawFittedText(
                        "\(firstItem.name): \(firstItem.state)",
                        at: NSPoint(x: col2X, y: bottomY),
                        maxWidth: colWidth,
                        size: min(17, max(13, contentRect.height * 0.16)),
                        weight: .medium
                    )
                }
            }
        }
    }

    private static func drawTodoWindow(
        text: String,
        shape: DisplayShape,
        window: NSRect,
        orientation: DisplayOrientation
    ) {
        let titleHeight = windowTitleHeight
        let originX = window.minX

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath.continuousRoundedRect(window, cornerRadius: cornerRadius)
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
        drawText("Todo", at: NSPoint(x: originX + 16, y: titleBarY + 7), size: 20, weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 28, y: titleBarY + 7))

        let contentRect = NSRect(
            x: window.minX + 16,
            y: window.minY + 10,
            width: window.width - 32,
            height: window.height - titleHeight - 18
        )

        let lines = text
            .split(whereSeparator: \.isNewline)
            .map(String.init)
        let effectiveLines = lines.isEmpty ? ["ADD A TASK"] : lines
        let usesTwoColumn = window.width >= 380 && effectiveLines.count >= 4

        if usesTwoColumn {
            let colWidth = (contentRect.width - 16) / 2
            let maxRows = 4
            let splitIndex = min(effectiveLines.count, (effectiveLines.count + 1) / 2)
            let col1 = Array(effectiveLines[..<splitIndex])
            let col2 = Array(effectiveLines[splitIndex...])
            let rowH = min(36, max(22, contentRect.height / CGFloat(max(1, maxRows))))
            let todoFont = min(19, max(14, rowH * 0.65))

            for (colIdx, colData) in [col1, col2].enumerated() {
                let colX = contentRect.minX + CGFloat(colIdx) * (colWidth + 16)
                for (rowIdx, item) in colData.prefix(maxRows).enumerated() {
                    let y = contentRect.maxY - CGFloat(rowIdx + 1) * rowH + 4
                    drawCheckbox(at: NSPoint(x: colX, y: y + 2), size: 14)
                    drawFixedSizeText(item, at: NSPoint(x: colX + 20, y: y), maxWidth: colWidth - 20, size: todoFont, weight: .semibold)
                }
            }
        } else {
            let maxCount = max(1, min(6, effectiveLines.count))
            let rowH = min(40, max(22, contentRect.height / CGFloat(maxCount)))
            let todoFont = min(22, max(15, rowH * 0.65))

            for (idx, item) in effectiveLines.prefix(maxCount).enumerated() {
                let y = contentRect.maxY - CGFloat(idx + 1) * rowH + (rowH * 0.15)
                drawCheckbox(at: NSPoint(x: contentRect.minX, y: y + 2), size: min(16, max(13, rowH * 0.5)))
                drawFixedSizeText(
                    item,
                    at: NSPoint(x: contentRect.minX + 22, y: y),
                    maxWidth: contentRect.width - 24,
                    size: todoFont,
                    weight: .semibold
                )
            }
        }
    }

    private static func drawWeekWindow(updatedAt: Date, window: NSRect) {
        let titleHeight = windowTitleHeight
        let originX = window.minX

        let cornerRadius = min(12, min(window.width, window.height) * 0.08)
        let outline = NSBezierPath.continuousRoundedRect(window, cornerRadius: cornerRadius)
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
        drawText("Week Calendar", at: NSPoint(x: originX + 16, y: titleBarY + 7), size: 20, weight: .bold)
        drawCloseBox(at: NSPoint(x: window.maxX - 28, y: titleBarY + 7))

        let contentRect = NSRect(
            x: window.minX + 12,
            y: window.minY + 10,
            width: window.width - 24,
            height: window.height - titleHeight - 18
        )

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        calendar.firstWeekday = 2 // Monday
        calendar.minimumDaysInFirstWeek = 4
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: updatedAt)?.start ?? updatedAt
        let month = calendar.component(.month, from: updatedAt)
        let day = calendar.component(.day, from: updatedAt)

        drawFittedText(
            "当前为 \(month) 月 \(day) 日",
            at: NSPoint(x: contentRect.minX + 4, y: contentRect.maxY - 26),
            maxWidth: contentRect.width - 8,
            size: min(22, max(16, contentRect.width * 0.085)),
            weight: .bold
        )

        let gridY = contentRect.minY + 4
        let gridHeight = max(50, contentRect.height - 38)
        let gridRect = NSRect(x: contentRect.minX, y: gridY, width: contentRect.width, height: gridHeight)
        let grid = NSBezierPath(rect: gridRect)
        grid.lineWidth = 2
        grid.stroke()

        let cellWidth = gridRect.width / 7
        let isNarrow = cellWidth < 38
        let labels = isNarrow ? ["M", "T", "W", "T", "F", "S", "S"] : ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]

        for index in 0..<7 {
            let cellRect = NSRect(
                x: gridRect.minX + CGFloat(index) * cellWidth,
                y: gridRect.minY,
                width: cellWidth,
                height: gridRect.height
            )
            if index > 0 {
                let sep = NSBezierPath()
                sep.move(to: NSPoint(x: cellRect.minX, y: cellRect.minY))
                sep.line(to: NSPoint(x: cellRect.minX, y: cellRect.maxY))
                sep.lineWidth = 1
                sep.stroke()
            }

            let currentDate = calendar.date(byAdding: .day, value: index, to: weekStart) ?? weekStart
            let dayNumber = calendar.component(.day, from: currentDate)
            let isToday = calendar.isDate(currentDate, inSameDayAs: updatedAt)

            if isToday {
                drawDitherFill(in: cellRect.insetBy(dx: 3, dy: 3))
                let todayBox = NSBezierPath.continuousRoundedRect(cellRect.insetBy(dx: 2, dy: 2), cornerRadius: 2)
                todayBox.lineWidth = 2
                todayBox.stroke()
            }

            let dayLabelHeight = gridRect.height * 0.36
            drawCenteredText(
                labels[index],
                in: NSRect(x: cellRect.minX, y: cellRect.maxY - dayLabelHeight - 2, width: cellRect.width, height: dayLabelHeight),
                size: min(17, max(12, cellWidth * 0.38)),
                weight: .bold
            )
            drawCenteredText(
                "\(dayNumber)",
                in: NSRect(x: cellRect.minX, y: cellRect.minY + 4, width: cellRect.width, height: gridRect.height - dayLabelHeight - 6),
                size: min(24, max(14, cellWidth * 0.52)),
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

    // These paths follow the 24x24 geometry of Tabler's open-source weather
    // SVGs, then get redrawn as monochrome AppKit paths. Keeping the source
    // geometry but using rounded strokes makes the icons survive 2-bit
    // quantization without looking like a scaled web icon.
    private static func drawWeatherIcon(weatherCode: Int?, at point: NSPoint, size: CGFloat) {
        switch weatherCode ?? -1 {
        case 0:
            drawWeatherSun(at: point, size: size)
        case 1, 2:
            drawWeatherSun(
                at: NSPoint(x: point.x + size * 0.01, y: point.y + size * 0.31),
                size: size * 0.56
            )
            drawWeatherCloud(
                at: NSPoint(x: point.x + size * 0.13, y: point.y + size * 0.01),
                size: size * 0.84
            )
        case 3:
            drawWeatherCloud(at: point, size: size)
        case 45, 48:
            drawWeatherFog(at: point, size: size)
        case 51...57, 61...67, 80...82:
            drawWeatherCloud(at: point, size: size)
            drawWeatherRain(at: point, size: size)
        case 71...77, 85, 86:
            drawWeatherCloud(at: point, size: size)
            drawWeatherSnow(at: point, size: size)
        case 95, 96, 99:
            drawWeatherCloud(at: point, size: size)
            drawWeatherLightning(at: point, size: size)
        default:
            drawWeatherCloud(at: point, size: size)
        }
    }

    private static func drawWeatherSun(at point: NSPoint, size: CGFloat) {
        guard size > 2 else { return }
        let center = weatherPoint(point, size: size, x: 12, y: 12)
        let radius = size * 4 / 24
        let disk = NSBezierPath(ovalIn: NSRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        drawWeatherStroke(disk, lineWidth: max(2, size * 2 / 24))

        let rays: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (3, 12, 4, 12), (12, 3, 12, 4), (20, 12, 21, 12), (12, 20, 12, 21),
            (5.6, 5.6, 6.3, 6.3), (18.4, 5.6, 17.7, 6.3),
            (18.4, 18.4, 19.1, 19.1), (5.6, 18.4, 4.9, 19.1)
        ]
        for (x1, y1, x2, y2) in rays {
            let path = NSBezierPath()
            path.move(to: weatherPoint(point, size: size, x: x1, y: y1))
            path.line(to: weatherPoint(point, size: size, x: x2, y: y2))
            drawWeatherStroke(path, lineWidth: max(2, size * 2 / 24))
        }
    }

    private static func drawWeatherCloud(at point: NSPoint, size: CGFloat) {
        guard size > 2 else { return }
        let path = tablerCloudPath(at: point, size: size)

        NSColor.white.setFill()
        path.fill()
        drawWeatherStroke(path, lineWidth: max(2, size * 2 / 24))
    }

    private static func drawWeatherRain(at point: NSPoint, size: CGFloat) {
        let drops: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (11, 13, 11, 15), (11, 17, 11, 19),
            (15, 13, 15, 15), (15, 17, 15, 19)
        ]
        for (x1, y1, x2, y2) in drops {
            let path = NSBezierPath()
            path.move(to: weatherPoint(point, size: size, x: x1, y: y1))
            path.line(to: weatherPoint(point, size: size, x: x2, y: y2))
            drawWeatherStroke(path, lineWidth: max(2, size * 2 / 24))
        }
    }

    private static func drawWeatherSnow(at point: NSPoint, size: CGFloat) {
        // Tabler's cloud-snow SVG uses small round marks. They retain their
        // shape better than thin six-point snowflakes at X3's resolution.
        NSColor.black.setFill()
        for (x, y) in [(11 as CGFloat, 15 as CGFloat), (11, 18), (11, 21), (15, 16), (15, 19)] {
            let center = weatherPoint(point, size: size, x: x, y: y)
            let radius = max(1.5, size * 0.045)
            NSBezierPath(ovalIn: NSRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )).fill()
        }
    }

    private static func drawWeatherLightning(at point: NSPoint, size: CGFloat) {
        let path = NSBezierPath()
        path.move(to: weatherPoint(point, size: size, x: 13, y: 14))
        path.line(to: weatherPoint(point, size: size, x: 11, y: 18))
        path.line(to: weatherPoint(point, size: size, x: 14, y: 18))
        path.line(to: weatherPoint(point, size: size, x: 12, y: 22))
        drawWeatherStroke(path, lineWidth: max(2.5, size * 2 / 24))
    }

    private static func drawWeatherFog(at point: NSPoint, size: CGFloat) {
        drawWeatherCloud(at: point, size: size)
        let lines: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (5, 20, 19, 20), (7, 22, 17, 22)
        ]
        for (x1, y1, x2, y2) in lines {
            let path = NSBezierPath()
            path.move(to: weatherPoint(point, size: size, x: x1, y: y1))
            path.line(to: weatherPoint(point, size: size, x: x2, y: y2))
            drawWeatherStroke(path, lineWidth: max(2, size * 2 / 24))
        }
    }

    private static func tablerCloudPath(at point: NSPoint, size: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            weatherPoint(point, size: size, x: x, y: y)
        }

        // Tabler outline cloud path, normalized from its 24x24 SVG viewBox.
        path.move(to: p(6.657, 18))
        path.curve(to: p(2, 13.517), controlPoint1: p(4.085, 18), controlPoint2: p(2, 15.993))
        path.curve(to: p(6.657, 9.035), controlPoint1: p(2, 11.042), controlPoint2: p(4.085, 9.035))
        path.curve(to: p(10.332, 5.262), controlPoint1: p(7.05, 7.273), controlPoint2: p(8.451, 5.835))
        path.curve(to: p(15.776, 6.262), controlPoint1: p(12.212, 4.690), controlPoint2: p(14.288, 5.069))
        path.curve(to: p(17.546, 11.031), controlPoint1: p(17.264, 7.452), controlPoint2: p(17.938, 9.269))
        path.line(to: p(18.536, 11.031))
        path.curve(to: p(22, 14.517), controlPoint1: p(20.449, 11.031), controlPoint2: p(22, 12.591))
        path.curve(to: p(18.535, 18.004), controlPoint1: p(22, 16.444), controlPoint2: p(20.449, 18.004))
        path.line(to: p(6.657, 18.004))
        path.close()
        return path
    }

    private static func weatherPoint(_ origin: NSPoint, size: CGFloat, x: CGFloat, y: CGFloat) -> NSPoint {
        NSPoint(
            x: origin.x + size * x / 24,
            y: origin.y + size * (1 - y / 24)
        )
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
        return NSBezierPath.continuousRoundedRect(rect, cornerRadius: cornerRadius)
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

    private static func drawCloseBox(at point: NSPoint) {
        let side: CGFloat = 20
        let lineWidth: CGFloat = 2
        let box = NSBezierPath(rect: NSRect(x: point.x, y: point.y, width: side, height: side))
        box.lineWidth = lineWidth
        box.stroke()
        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: point.x + side * 0.22, y: point.y + side * 0.22))
        cross.line(to: NSPoint(x: point.x + side * 0.78, y: point.y + side * 0.78))
        cross.move(to: NSPoint(x: point.x + side * 0.78, y: point.y + side * 0.22))
        cross.line(to: NSPoint(x: point.x + side * 0.22, y: point.y + side * 0.78))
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

extension NSBezierPath {
    /// Creates a curvature-continuous (squircle / G2 continuous) rounded rectangle path using cubic Bézier curves.
    static func continuousRoundedRect(_ rect: NSRect, cornerRadius: CGFloat) -> NSBezierPath {
        let maxR = min(rect.width, rect.height) / 2
        let r = max(0, min(cornerRadius, maxR))
        if r <= 0 {
            return NSBezierPath(rect: rect)
        }

        // Apple squircle continuous curvature ratio (approx 1.528665)
        let l = min(r * 1.528665, maxR)
        let c = l / 1.528665

        let path = NSBezierPath()
        let minX = rect.minX
        let maxX = rect.maxX
        let minY = rect.minY
        let maxY = rect.maxY

        // Start on top edge after top-left corner
        path.move(to: NSPoint(x: minX + l, y: maxY))

        // Top edge
        path.line(to: NSPoint(x: maxX - l, y: maxY))

        // Top-Right corner (G2 continuous cubic Bezier)
        path.curve(
            to: NSPoint(x: maxX - c * 0.292893, y: maxY - c * 0.292893),
            controlPoint1: NSPoint(x: maxX - l + c * 0.528665, y: maxY),
            controlPoint2: NSPoint(x: maxX - c * 0.627446, y: maxY)
        )
        path.curve(
            to: NSPoint(x: maxX, y: maxY - l),
            controlPoint1: NSPoint(x: maxX, y: maxY - c * 0.627446),
            controlPoint2: NSPoint(x: maxX, y: maxY - l + c * 0.528665)
        )

        // Right edge
        path.line(to: NSPoint(x: maxX, y: minY + l))

        // Bottom-Right corner
        path.curve(
            to: NSPoint(x: maxX - c * 0.292893, y: minY + c * 0.292893),
            controlPoint1: NSPoint(x: maxX, y: minY + l - c * 0.528665),
            controlPoint2: NSPoint(x: maxX, y: minY + c * 0.627446)
        )
        path.curve(
            to: NSPoint(x: maxX - l, y: minY),
            controlPoint1: NSPoint(x: maxX - c * 0.627446, y: minY),
            controlPoint2: NSPoint(x: maxX - l + c * 0.528665, y: minY)
        )

        // Bottom edge
        path.line(to: NSPoint(x: minX + l, y: minY))

        // Bottom-Left corner
        path.curve(
            to: NSPoint(x: minX + c * 0.292893, y: minY + c * 0.292893),
            controlPoint1: NSPoint(x: minX + l - c * 0.528665, y: minY),
            controlPoint2: NSPoint(x: minX + c * 0.627446, y: minY)
        )
        path.curve(
            to: NSPoint(x: minX, y: minY + l),
            controlPoint1: NSPoint(x: minX, y: minY + c * 0.627446),
            controlPoint2: NSPoint(x: minX, y: minY + l - c * 0.528665)
        )

        // Left edge
        path.line(to: NSPoint(x: minX, y: maxY - l))

        // Top-Left corner
        path.curve(
            to: NSPoint(x: minX + c * 0.292893, y: maxY - c * 0.292893),
            controlPoint1: NSPoint(x: minX, y: maxY - l + c * 0.528665),
            controlPoint2: NSPoint(x: minX, y: maxY - c * 0.627446)
        )
        path.curve(
            to: NSPoint(x: minX + l, y: maxY),
            controlPoint1: NSPoint(x: minX + c * 0.627446, y: maxY),
            controlPoint2: NSPoint(x: minX + l - c * 0.528665, y: maxY)
        )

        path.close()
        return path
    }
}
