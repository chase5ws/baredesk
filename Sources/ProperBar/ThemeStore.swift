import AppKit
import CoreImage
import ImageIO
import ProperBarCore
import UniformTypeIdentifiers

final class ThemeStore: ObservableObject {
    static let shared = ThemeStore()
    static let changed = Notification.Name("com.chase5ws.baredesk.theme")

    @Published private(set) var theme = DockTheme()
    @Published private(set) var picture: CGImage?

    private let file: URL?
    private let queue = DispatchQueue(label: "properbar.theme", qos: .userInitiated)
    private var pictureStamp: String?
    private var watches: [DispatchSourceFileSystemObject] = []
    private var pendingReload: DispatchWorkItem?
    private var pendingSave: DispatchWorkItem?

    init() {
        let shared = URL.applicationSupportDirectory.appending(path: "BareDesk/dock-theme.json")
        file = Demo.value("--theme-file").map { URL(fileURLWithPath: $0) } ?? (Demo.isOn ? nil : shared)
    }

    func start() {
        guard let file else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        DistributedNotificationCenter.default().addObserver(forName: Self.changed, object: nil, queue: .main) { [weak self] _ in
            self?.scheduleReload()
        }
        // Read before the first bar is drawn, so the Dock does not open with one size and settle on another.
        theme = DockTheme.parse(readRegularFile(file.path, limit: DockTheme.maxFileSize))
        loadPicture()
        watch()
    }

    func edit(_ change: (inout DockTheme) -> Void) {
        var next = theme
        change(&next)
        guard next != theme else { return }
        theme = next
        loadPicture()
        pendingSave?.cancel()
        let save = DispatchWorkItem { [weak self] in self?.save() }
        pendingSave = save
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: save)
    }

    func flush() {
        guard pendingSave != nil else { return }
        pendingSave?.cancel()
        save()
    }

    private func save() {
        pendingSave = nil
        guard let file, let data = try? theme.json() else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    private func scheduleReload() {
        pendingReload?.cancel()
        let reload = DispatchWorkItem { [weak self] in self?.reload() }
        pendingReload = reload
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: reload)
    }

    private func reload() {
        guard let file, pendingSave == nil else { return }
        watch()
        queue.async { [weak self] in
            let next = DockTheme.parse(readRegularFile(file.path, limit: DockTheme.maxFileSize))
            DispatchQueue.main.async {
                guard let self, self.pendingSave == nil else { return }
                if next != self.theme { self.theme = next }
                self.loadPicture()
            }
        }
    }

    // An atomic save replaces the file, which only the folder reports; an edit in place is only reported by the file.
    private func watch() {
        guard let file else { return }
        watches.forEach { $0.cancel() }
        watches = [file.deletingLastPathComponent(), file].compactMap { url in
            let handle = open(url.path, O_EVTONLY | O_NONBLOCK | O_CLOEXEC)
            guard handle >= 0 else { return nil }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: handle, eventMask: [.write, .extend, .delete, .rename], queue: .main)
            source.setEventHandler { [weak self] in self?.scheduleReload() }
            source.setCancelHandler { close(handle) }
            source.resume()
            return source
        }
    }

    private func loadPicture() {
        let path = theme.background.path
        queue.async { [weak self] in
            let stamp = path.map(Self.stamp)
            let known = DispatchQueue.main.sync { self?.pictureStamp }
            guard stamp != known else { return }
            let picture = path.flatMap(ThemePicture.load)
            DispatchQueue.main.async {
                guard let self, self.theme.background.path == path else { return }
                self.pictureStamp = stamp
                self.picture = picture
            }
        }
    }

    private static func stamp(_ path: String) -> String {
        var info = stat()
        guard lstat(path, &info) == 0 else { return path + "|missing" }
        return "\(path)|\(info.st_ino)|\(info.st_size)|\(info.st_mtimespec.tv_sec).\(info.st_mtimespec.tv_nsec)"
    }
}

enum ThemePicture {
    static let maxFileSize = 64 * 1024 * 1024
    static let maxPixels = 200_000_000
    static let maxSide = 4096

    static func load(_ path: String) -> CGImage? {
        guard let data = readRegularFile(path, limit: maxFileSize),
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let type = CGImageSourceGetType(source), UTType(type as String)?.conforms(to: .image) == true,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width <= maxPixels / height else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide, kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
    }

    /// Crops or tiles, then blurs, once: drawing the Dock afterwards costs no more than any other image.
    static func render(_ picture: CGImage, size: CGSize, scale: CGFloat, fit: DockTheme.Fit, blur: Double) -> CGImage? {
        let canvas = CGRect(x: 0, y: 0, width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        guard canvas.width >= 1, canvas.height >= 1,
              let context = CGContext(data: nil, width: Int(canvas.width), height: Int(canvas.height), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.interpolationQuality = .high
        let width = CGFloat(picture.width), height = CGFloat(picture.height)
        switch fit {
        case .fill:
            let factor = max(canvas.width / width, canvas.height / height)
            let drawn = CGSize(width: width * factor, height: height * factor)
            context.draw(picture, in: CGRect(x: (canvas.width - drawn.width) / 2, y: (canvas.height - drawn.height) / 2,
                                             width: drawn.width, height: drawn.height))
        case .tile:
            let factor = min(scale, canvas.height / height)
            let tile = CGSize(width: max(4, (width * factor).rounded()), height: max(4, (height * factor).rounded()))
            context.draw(picture, in: CGRect(origin: CGPoint(x: 0, y: canvas.height - tile.height), size: tile), byTiling: true)
        }
        guard let image = context.makeImage(), blur > 0 else { return context.makeImage() }
        let input = CIImage(cgImage: image)
        let output = input.clampedToExtent().applyingGaussianBlur(sigma: blur * scale / 2).cropped(to: input.extent)
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(output, from: input.extent) ?? image
    }
}
