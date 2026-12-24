import Foundation

/// `dock-theme.json`, shared with CrewDeck. Anything unreadable means the default look; every number is clamped.
public struct DockTheme: Codable, Equatable, Sendable {
    public enum Fit: String, Codable, CaseIterable, Sendable { case fill, tile }

    public struct Background: Codable, Equatable, Sendable {
        public var path: String?
        public var fit = Fit.fill
        public var opacity = 1.0
        public var blur = 0.0

        private enum CodingKeys: String, CodingKey { case path, fit, opacity, blur }

        public init() {}

        public init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            path = try values.decodeIfPresent(String.self, forKey: .path).flatMap { $0.hasPrefix("/") && !$0.contains("\0") ? $0 : nil }
            fit = try values.decodeIfPresent(Fit.self, forKey: .fit) ?? fit
            opacity = clamp(try values.decodeIfPresent(Double.self, forKey: .opacity) ?? opacity, 0...1)
            blur = clamp(try values.decodeIfPresent(Double.self, forKey: .blur) ?? blur, DockTheme.blurRange)
        }

        public func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(path, forKey: .path)
            try values.encode(fit, forKey: .fit)
            try values.encode(clamp(opacity, 0...1), forKey: .opacity)
            try values.encode(clamp(blur, DockTheme.blurRange), forKey: .blur)
        }
    }

    public static let maxFileSize = 64 * 1024
    public static let blurRange = 0.0...40.0

    public var background = Background()
    public var tint: String?
    public var tintOpacity = 0.3
    public var clickBounce = true
    public var magnify = 0.5

    private enum CodingKeys: String, CodingKey { case version, background, tint, tintOpacity, clickBounce, magnify }

    public init() {}

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        guard try values.decode(Int.self, forKey: .version) == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: values, debugDescription: "unknown version")
        }
        background = try values.decodeIfPresent(Background.self, forKey: .background) ?? background
        tint = try values.decodeIfPresent(String.self, forKey: .tint).flatMap { Self.rgb($0) == nil ? nil : $0 }
        tintOpacity = clamp(try values.decodeIfPresent(Double.self, forKey: .tintOpacity) ?? tintOpacity, 0...1)
        clickBounce = try values.decodeIfPresent(Bool.self, forKey: .clickBounce) ?? clickBounce
        magnify = clamp(try values.decodeIfPresent(Double.self, forKey: .magnify) ?? magnify, 0...1)
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(1, forKey: .version)
        try values.encode(background, forKey: .background)
        try values.encode(tint.flatMap { Self.rgb($0) == nil ? nil : $0 }, forKey: .tint)
        try values.encode(clamp(tintOpacity, 0...1), forKey: .tintOpacity)
        try values.encode(clickBounce, forKey: .clickBounce)
        try values.encode(clamp(magnify, 0...1), forKey: .magnify)
    }

    public static func parse(_ data: Data?) -> DockTheme {
        guard let data, data.count <= maxFileSize else { return DockTheme() }
        return (try? JSONDecoder().decode(DockTheme.self, from: data)) ?? DockTheme()
    }

    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    public static func rgb(_ hex: String) -> (red: Double, green: Double, blue: Double)? {
        guard hex.utf8.count == 7, hex.hasPrefix("#"), hex.dropFirst().allSatisfy(\.isHexDigit),
              let value = Int(hex.dropFirst(), radix: 16) else { return nil }
        return (Double(value >> 16) / 255, Double(value >> 8 & 0xFF) / 255, Double(value & 0xFF) / 255)
    }
}

private func clamp(_ value: Double, _ range: ClosedRange<Double>) -> Double {
    value.isFinite ? min(max(value, range.lowerBound), range.upperBound) : range.lowerBound
}

/// Reads a whole regular file, or nothing: a symlink, folder, pipe, device or oversized file is refused before it is read.
public func readRegularFile(_ path: String, limit: Int) -> Data? {
    let file = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    guard file >= 0 else { return nil }
    let handle = FileHandle(fileDescriptor: file, closeOnDealloc: true)
    var info = stat()
    guard fstat(file, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size > 0, info.st_size <= limit else { return nil }
    guard let data = try? handle.read(upToCount: limit + 1), data.count <= limit else { return nil }
    return data
}
