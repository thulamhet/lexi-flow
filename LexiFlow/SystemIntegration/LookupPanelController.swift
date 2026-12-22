import SwiftUI

enum PanelPositioner {
    static func origin(at point: CGPoint, size: CGSize, frame: CGRect) -> CGPoint {
        let below = point.y - size.height - 18
        let y = below >= frame.minY ? below : point.y + 20
        return CGPoint(x: max(frame.minX, min(point.x + 12, frame.maxX - size.width)),
                       y: max(frame.minY, min(y, frame.maxY - size.height)))
    }
}

@MainActor final class LookupPanelController {
    private let pronunciation = Pronunciation()
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: true)

    var openSense: (UUID) -> Void = { _ in }
    private let library: LibraryViewModel

    init(library: LibraryViewModel) {
        self.library = library
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
    }

    func show(_ selection: CapturedText, at point: CGPoint, state: LookupViewModel.State, close: @escaping () -> Void) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) else { return }
        let view = NSHostingView(rootView: LookupView(library: library, selection: selection, state: state, pronounce: { [pronunciation] in
            pronunciation.play(selection.text)
        }, close: close, openSense: openSense))
        let size = view.fittingSize
        let origin = PanelPositioner.origin(at: point, size: size, frame: screen.visibleFrame.insetBy(dx: 6, dy: 6))
        panel.contentView = view
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        pronunciation.stop()
        panel.orderOut(nil)
        panel.contentView = nil
    }
}
