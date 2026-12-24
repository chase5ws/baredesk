import AppKit
import Combine
import ProperBarCore

/// The Dock's body: glass, then the chosen picture and tint, then a faint sheen along the top edge.
final class DockBackdrop: NSView {
    private let glass: NSView
    private let body = NSView()
    private let picture = CALayer()
    private let tint = CALayer()
    private let sheen = CAGradientLayer()
    private let rim = CALayer()
    private var rendered = ""
    private var layout = DockStage.Layout()
    private var subscription: AnyCancellable?

    init() {
        glass = Chrome.wrap(body, cornerRadius: SystemDockLook.cornerRadius)
        super.init(frame: .zero)
        body.wantsLayer = true
        body.layer?.masksToBounds = true
        body.layer?.cornerRadius = SystemDockLook.cornerRadius
        body.layer?.cornerCurve = .continuous
        picture.contentsGravity = .resizeAspectFill
        sheen.startPoint = CGPoint(x: 0.5, y: 1)
        sheen.endPoint = CGPoint(x: 0.5, y: 0)
        sheen.locations = [0, 0.35, 1]
        rim.cornerRadius = SystemDockLook.cornerRadius
        rim.cornerCurve = .continuous
        rim.borderWidth = 1
        for layer in [picture, tint, sheen, rim] { body.layer?.addSublayer(layer) }
        glass.autoresizingMask = [.width, .height]
        addSubview(glass)
        let store = ThemeStore.shared
        subscription = store.$theme.combineLatest(store.$picture).receive(on: RunLoop.main).sink { [weak self] _ in self?.apply() }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        apply()
    }

    func place(_ next: DockStage.Layout) {
        layout = next
        frame = next.background
        withoutAnimation {
            let bounds = CGRect(origin: .zero, size: next.background.size)
            for layer in [tint, sheen, rim] { layer.frame = bounds }
            // Held still on screen: the Dock widens over the picture instead of stretching it.
            picture.frame = CGRect(x: next.centre - next.panel.minX - next.background.minX - pictureWidth / 2, y: 0,
                                   width: pictureWidth, height: bounds.height)
        }
        renderPicture()
    }

    private var pictureWidth: CGFloat { (layout.fullWidth / 64).rounded(.up) * 64 }

    private func apply() {
        let theme = ThemeStore.shared.theme
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        withoutAnimation {
            picture.opacity = Float(theme.background.opacity)
            let rgb = theme.tint.flatMap(DockTheme.rgb)
            tint.backgroundColor = rgb.map { CGColor(srgbRed: $0.red, green: $0.green, blue: $0.blue, alpha: theme.tintOpacity) }
            sheen.colors = [dark ? 0.12 : 0.28, dark ? 0.03 : 0.06, 0].map { CGColor(gray: 1, alpha: $0) }
            rim.borderColor = CGColor(gray: 1, alpha: dark ? 0.16 : 0.34)
        }
        renderPicture()
    }

    private func renderPicture() {
        let store = ThemeStore.shared, theme = store.theme.background
        guard let source = store.picture else {
            rendered = ""
            if picture.contents != nil { withoutAnimation { picture.contents = nil } }
            return
        }
        let size = CGSize(width: pictureWidth, height: layout.background.height), scale = window?.backingScaleFactor ?? 2
        guard size.width > 0, size.height > 0 else { return }
        let key = "\(ObjectIdentifier(source)) \(size) \(scale) \(theme.fit) \(theme.blur)"
        guard key != rendered else { return }
        rendered = key
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let image = ThemePicture.render(source, size: size, scale: scale, fit: theme.fit, blur: theme.blur)
            DispatchQueue.main.async {
                guard let self, self.rendered == key else { return }
                self.withoutAnimation { self.picture.contents = image }
            }
        }
    }

    private func withoutAnimation(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }
}

/// A window of its own: drawn in the Dock's, the shadow would catch clicks meant for what is behind it.
final class DockShadow {
    let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private static let margin: CGFloat = 32
    private let shadow = CALayer()
    private let hole = CAShapeLayer()

    init(behavior: NSWindow.CollectionBehavior) {
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.bar.rawValue - 1)
        panel.collectionBehavior = behavior
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        let view = NSView()
        view.wantsLayer = true
        panel.contentView = view
        shadow.shadowOpacity = 0.28
        shadow.shadowRadius = 11
        shadow.shadowOffset = CGSize(width: 0, height: -4)
        hole.fillRule = .evenOdd
        shadow.mask = hole
        view.layer?.addSublayer(shadow)
    }

    func place(_ layout: DockStage.Layout) {
        let margin = Self.margin
        let frame = layout.panel.insetBy(dx: -margin, dy: 0)
        panel.setFrame(CGRect(x: frame.minX, y: layout.panel.minY - margin, width: frame.width, height: layout.background.height + 2 * margin),
                       display: false)
        let body = layout.background.offsetBy(dx: margin, dy: margin)
        let radius = min(SystemDockLook.cornerRadius, body.width / 2, body.height / 2)
        let path = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)
        let outside = CGMutablePath()
        outside.addRect(CGRect(origin: .zero, size: panel.frame.size))
        outside.addPath(path)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shadow.frame = CGRect(origin: .zero, size: panel.frame.size)
        shadow.shadowPath = path
        hole.frame = shadow.bounds
        hole.path = outside
        CATransaction.commit()
    }
}
