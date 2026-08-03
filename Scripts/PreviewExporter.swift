import Foundation

@main
struct PreviewExporter {
    static func main() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let outputDirectory = root.appendingPathComponent("Build", isDirectory: true)
        let weather = WeatherSnapshot(
            locationName: "北京",
            temperature: 27,
            apparentTemperature: 29,
            high: 31,
            low: 23,
            weatherCode: 2,
            condition: "少云",
            fetchedAt: .now
        )
        let rendered = RetroDisplayRenderer.render(
            usage: .preview,
            weather: weather,
            deviceModel: "xteink-x3",
            updatedAt: .now,
            petFrame: CodexPetFrameProvider.shared.currentFrame()
        )
        try rendered.pngData.write(to: outputDirectory.appendingPathComponent("CodexBoardPreview.png"), options: .atomic)
        try rendered.bmpData.write(to: outputDirectory.appendingPathComponent("CodexBoardPreview.bmp"), options: .atomic)
    }
}
