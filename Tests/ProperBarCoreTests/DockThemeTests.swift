import Foundation
import Testing
@testable import ProperBarCore

private func parse(_ json: String) -> DockTheme { DockTheme.parse(Data(json.utf8)) }

@Test func aFullThemeIsRead() {
    let theme = parse(##"{"version":1,"background":{"path":"/a/b.png","fit":"tile","opacity":0.6,"blur":12},"tint":"#FF8000","tintOpacity":0.4,"clickBounce":false,"magnify":0.8}"##)
    #expect(theme.background.path == "/a/b.png")
    #expect(theme.background.fit == .tile)
    #expect(theme.background.opacity == 0.6 && theme.background.blur == 12)
    #expect(theme.tint == "#FF8000" && theme.tintOpacity == 0.4)
    #expect(!theme.clickBounce && theme.magnify == 0.8)
}

@Test func numbersAreClamped() {
    let theme = parse(#"{"version":1,"background":{"path":null,"fit":"fill","opacity":7,"blur":-3},"tint":null,"tintOpacity":-1,"clickBounce":true,"magnify":1e300}"#)
    #expect(theme.background.opacity == 1 && theme.background.blur == 0)
    #expect(theme.tintOpacity == 0 && theme.magnify == 1)
    #expect(parse(#"{"version":1,"background":{"blur":4000}}"#).background.blur == 40)
}

@Test(arguments: ["", "{", "[]", "null", #"{"version":2,"magnify":1}"#, #"{"magnify":1}"#, #"{"version":1,"magnify":"big"}"#,
                  #"{"version":1,"background":{"fit":"stretch"}}"#])
func brokenThemesGiveTheDefaultLook(_ json: String) {
    #expect(parse(json) == DockTheme())
}

@Test func missingAndOversizedThemesGiveTheDefaultLook() {
    #expect(DockTheme.parse(nil) == DockTheme())
    let padding = String(repeating: " ", count: DockTheme.maxFileSize)
    #expect(parse(#"{"version":1,"magnify":1}"# + padding) == DockTheme())
}

@Test func relativePathsAndBadColoursAreIgnored() {
    let theme = parse(##"{"version":1,"background":{"path":"../x.png"},"tint":"#12345G","magnify":1}"##)
    #expect(theme.background.path == nil && theme.tint == nil && theme.magnify == 1)
    #expect(DockTheme.rgb("#+12345") == nil && DockTheme.rgb("red") == nil)
    #expect(DockTheme.rgb("#FF0000")?.red == 1)
}

@Test func aSavedThemeHasEveryKeyAndReadsBackTheSame() throws {
    var theme = DockTheme()
    theme.magnify = 0.25
    let data = try theme.json()
    let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(Set(object.keys) == ["version", "background", "tint", "tintOpacity", "clickBounce", "magnify"])
    #expect(object["tint"] is NSNull)
    let background = try #require(object["background"] as? [String: Any])
    #expect(Set(background.keys) == ["path", "fit", "opacity", "blur"])
    #expect(background["path"] is NSNull)
    #expect(DockTheme.parse(data) == theme)
}

@Test func onlyRegularFilesWithinTheLimitAreRead() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appending(path: "file"), link = folder.appending(path: "link"), pipe = folder.appending(path: "pipe")
    try Data(count: 100).write(to: file)
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
    #expect(mkfifo(pipe.path, 0o600) == 0)
    #expect(readRegularFile(file.path, limit: 100)?.count == 100)
    #expect(readRegularFile(file.path, limit: 99) == nil)
    for path in [link.path, pipe.path, folder.path, "/dev/zero", folder.path + "/none"] {
        #expect(readRegularFile(path, limit: 100) == nil)
    }
}
