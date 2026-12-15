import AppKit
import Foundation

final class SplashWindow: NSWindow {
    var onSkipRequested: (() -> Void)?
    private var openTime: CFTimeInterval = CACurrentMediaTime()

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    static func activeScreen() -> NSScreen {
        let mouseLoc = NSEvent.mouseLocation
        for screen in NSScreen.screens where NSMouseInRect(mouseLoc, screen.frame, false) {
            return screen
        }
        return NSScreen.main ?? NSScreen.screens[0]
    }

    convenience init(screen: NSScreen) {
        self.init(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: screen
        )
        self.setFrame(screen.frame, display: true)
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.level = .screenSaver
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        self.ignoresMouseEvents = false
        self.isReleasedWhenClosed = false
        self.openTime = CACurrentMediaTime()
    }

    override func keyDown(with event: NSEvent) {
        // Esc (53), Space (49), Return (36), Keypad Enter (76)
        switch event.keyCode {
        case 53, 49, 36, 76:
            onSkipRequested?()
        default:
            break
        }
    }

    override func mouseDown(with event: NSEvent) {
        if CACurrentMediaTime() - openTime > 0.35 {
            onSkipRequested?()
        }
    }
}
