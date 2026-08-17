import AppKit
import Foundation

@main
struct SmokeTests {
    static func main() throws {
        let sample = """
        {"rateLimits":{"limitId":"codex","primary":{"usedPercent":42,"windowDurationMins":300,"resetsAt":1785679620},"secondary":{"usedPercent":18,"windowDurationMins":10080,"resetsAt":1786203188},"credits":{"hasCredits":true,"unlimited":false,"balance":12.5},"planType":"plus","rateLimitReachedType":null}}
        """
        let parsed = try CodexRateLimitsParser.parse(data: Data(sample.utf8))
        precondition(parsed.usedPercent == 42)
        precondition(parsed.remainingPercent == 58)
        precondition(parsed.secondaryRemainingPercent == 82)
        precondition(parsed.primaryWindowMinutes == 300)
        precondition(parsed.windowSummary == "5H / WEEK")
        precondition(parsed.credits == 12.5)

        let urlPairing = DevicePairingQRParser.parse("https://airpage.yunhug.com/?id=AbCdEfGh12345678&type=xteink-x3")
        precondition(urlPairing?.id == "AbCdEfGh12345678")
        precondition(urlPairing?.model == "xteink-x3")
        let jsonPairing = DevicePairingQRParser.parse("{\"deviceId\":\"AbCdEfGh12345678\",\"model\":\"xteink x4\"}")
        precondition(jsonPairing?.id == "AbCdEfGh12345678")
        precondition(jsonPairing?.model == "xteink-x4")

        let rendered = RetroDisplayRenderer.render(
            usage: parsed,
            weather: WeatherSnapshot(
                locationName: "北京",
                temperature: 27,
                apparentTemperature: 29,
                high: 31,
                low: 23,
                weatherCode: 2,
                condition: "少云",
                fetchedAt: .now
            ),
            deviceModel: "xteink-x3",
            updatedAt: .now
        )
        precondition(rendered.pngData.count > 1000)
        let expectedRowBytes = ((RetroDisplayRenderer.width * 2 + 31) / 32) * 4
        let expectedBMPSize = 14 + 40 + 16 + expectedRowBytes * RetroDisplayRenderer.height
        precondition(rendered.bmpData.count == expectedBMPSize)
        precondition(rendered.bmpData[0] == 0x42 && rendered.bmpData[1] == 0x4D)
        precondition(rendered.bmpData[28] == 2 && rendered.bmpData[29] == 0)
        precondition(rendered.bmpData[46] == 4 && rendered.bmpData[47] == 0)

        var landscapeLayout = DisplayLayout.default
        landscapeLayout.setVisible(true, for: .todo)
        landscapeLayout.setVisible(true, for: .week)
        landscapeLayout.setOrientation(.landscape)
        landscapeLayout.autoArrangeVisible()
        precondition(landscapeLayout.orientation == .landscape)
        precondition(landscapeLayout.canvasWidth == 792)
        precondition(landscapeLayout.canvasHeight == 528)
        let encodedLandscapeLayout = try JSONEncoder().encode(landscapeLayout)
        let decodedLandscapeLayout = try JSONDecoder().decode(DisplayLayout.self, from: encodedLandscapeLayout)
        precondition(decodedLandscapeLayout.orientation == .landscape)
        precondition(decodedLandscapeLayout.palette == .blackOnWhite)
        let preset = DisplayPreset(
            name: "横屏工作布局",
            layout: landscapeLayout,
            todoText: "检查天气",
            displayLogo: "",
            displayMenuText: "File   View",
            showPet: false
        )
        let decodedPreset = try JSONDecoder().decode(DisplayPreset.self, from: JSONEncoder().encode(preset))
        precondition(decodedPreset == preset)
        let landscapeRendered = RetroDisplayRenderer.render(
            usage: parsed,
            weather: WeatherSnapshot.beijing,
            deviceModel: "xteink-x3",
            updatedAt: .now,
            layout: landscapeLayout,
            todoText: "One task\nAnother task"
        )
        let landscapePreview = NSBitmapImageRep(data: landscapeRendered.pngData)
        precondition(landscapePreview?.pixelsWide == 792)
        precondition(landscapePreview?.pixelsHigh == 528)
        // Upload remains a physical X3 portrait bitmap after the logical
        // landscape canvas is rotated into the device buffer.
        precondition(landscapeRendered.bmpData.count == expectedBMPSize)
        precondition(landscapeRendered.bmpData[28] == 2 && landscapeRendered.bmpData[29] == 0)

        var invertedLayout = landscapeLayout
        invertedLayout.palette = .whiteOnBlack
        let invertedRendered = RetroDisplayRenderer.render(
            usage: parsed,
            weather: WeatherSnapshot.beijing,
            deviceModel: "xteink-x3",
            updatedAt: .now,
            layout: invertedLayout
        )
        let invertedPreview = NSBitmapImageRep(data: invertedRendered.pngData)
        precondition(invertedPreview?.pixelsWide == 792)
        precondition(invertedPreview?.pixelsHigh == 528)
        precondition(invertedRendered.bmpData.count == expectedBMPSize)

        let defaultTodo = DisplayLayout.default.window(for: .todo)
        precondition(defaultTodo.shape == .rectangle)
        precondition(defaultTodo.frame.height > defaultTodo.frame.width)

        var layout = DisplayLayout.default
        layout.setVisible(true, for: .todo)
        layout.setVisible(true, for: .week)
        layout.autoArrangeVisible()
        precondition(layout.visibleWindows.count == 4)
        layout.setShape(.square, for: .todo)
        let squareTodo = layout.window(for: .todo)
        precondition(squareTodo.frame.width == squareTodo.frame.height)
        layout.setShape(.square, for: .weather)
        let weatherWindow = layout.window(for: .weather)
        precondition(weatherWindow.frame.width == weatherWindow.frame.height)
        layout.moveLayer(.codex, towardFront: true)
        layout.setVisible(true, for: .homeAssistant)
        layout.autoArrangeVisible()
        precondition(layout.visibleWindows.count == 5)

        let haMock = HomeAssistantSnapshot.mock(isConfigured: true)
        precondition(haMock.temperatureText == "23.8°C")
        precondition(haMock.humidityText == "55%")
        precondition(haMock.lightsSummary == "3 / 8 开启")

        let customRendered = RetroDisplayRenderer.render(
            usage: parsed,
            weather: WeatherSnapshot.beijing,
            homeAssistant: haMock,
            deviceModel: "xteink-x3",
            updatedAt: .now,
            layout: layout,
            todoText: "One task\nAnother task",
            menuLogo: "★",
            menuText: "File   View   Board"
        )
        precondition(customRendered.pngData.count > 1000)
        precondition(customRendered.bmpData.count == expectedBMPSize)

        print("Smoke tests passed: parser and renderer")
    }
}
