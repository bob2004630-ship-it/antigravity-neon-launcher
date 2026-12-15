import AppKit
import Foundation

final class SplashAppDelegate: NSObject, NSApplicationDelegate {
    private let cfg: LauncherConfig
    private let launcher: AppLauncher
    private var window: SplashWindow?
    private var stageView: NeonStageView?

    init(cfg: LauncherConfig, launcher: AppLauncher) {
        self.cfg = cfg
        self.launcher = launcher
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let screen = SplashWindow.activeScreen()
        let win = SplashWindow(screen: screen)

        let stage = NeonStageView(
            frame: CGRect(origin: .zero, size: screen.frame.size),
            cfg: cfg,
            launcher: launcher,
            screenScale: screen.backingScaleFactor,
            onRequestClickThrough: { [weak win] in
                win?.ignoresMouseEvents = true
            },
            onFinished: { [weak win] in
                win?.orderOut(nil)
                NSApp.terminate(nil)
            }
        )

        win.contentView = stage
        win.onSkipRequested = { [weak stage] in
            stage?.triggerFastFade()
        }

        self.window = win
        self.stageView = stage

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        stage.startAnimation()
    }
}

// MARK: - CLI Argument Parsing

var configOverride: String?
var portOverride: Int?
var previewFlag = false
var fastFlag = false
var noSplashFlag = false
var injectOnlyFlag = false
var debugFlag = false
var snapshots: [(Double, String)] = []

for arg in CommandLine.arguments.dropFirst() {
    switch arg {
    case "--preview", "-p":
        previewFlag = true
    case "--fast", "-f":
        fastFlag = true
    case "--no-splash":
        noSplashFlag = true
    case "--inject-only":
        injectOnlyFlag = true
    case "--debug":
        debugFlag = true
    case "--help", "-h":
        print("""
        Antigravity Neon Launcher (macOS Native)

        Usage: AntigravityNeonLauncher [options]
          --preview, -p              Play 4-Act splash animation only (do not launch Antigravity)
          --fast, -f                 Play animation at 0.85x speed
          --no-splash                Skip splash, launch Antigravity with proxy + Nebula Logo
          --inject-only              Run CDP Nebula Logo injector only and exit once ready
          --port=<N>                 Override CDP remote debugging port (default: 19222)
          --config=<path>            Use a custom config.ini path
          --debug                    Write injector debug logs to ~/Library/Caches/antigravity-neon/
        """)
        exit(0)
    default:
        if arg.hasPrefix("--config=") {
            configOverride = String(arg.dropFirst("--config=".count))
        } else if arg.hasPrefix("--port="), let p = Int(arg.dropFirst("--port=".count)), p > 0, p < 65536 {
            portOverride = p
        } else if arg.hasPrefix("--snapshot=") {
            let spec = String(arg.dropFirst("--snapshot=".count))
            if let colon = spec.firstIndex(of: ":"),
               let sec = Double(spec[..<colon]) {
                let path = String(spec[spec.index(after: colon)...])
                snapshots.append((sec, path))
            }
        }
    }
}

let cfg = LauncherConfig.load(explicitPath: configOverride)
if let p = portOverride { cfg.debugPort = p }
if previewFlag { cfg.previewOnly = true }
if fastFlag { cfg.speedScale = 0.85 }
if debugFlag { cfg.debugLog = true }

// Mode 1: Detached zero-resident CDP Nebula Logo injector
if injectOnlyFlag {
    let injector = NebulaInjector(cfg: cfg, portOverride: portOverride, forceDebugLog: debugFlag)
    exit(injector.runBlocking())
}

// Mode 2: Headless snapshot mode for visual verification
if !snapshots.isEmpty {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    cfg.previewOnly = true
    let launcher = AppLauncher(cfg: cfg, configPathOverride: configOverride, forceDebugLog: debugFlag)
    let stage = NeonStageView(
        frame: CGRect(x: 0, y: 0, width: 1280, height: 720),
        cfg: cfg,
        launcher: launcher,
        screenScale: 2.0,
        onRequestClickThrough: {},
        onFinished: {}
    )
    for (sec, outPath) in snapshots {
        do {
            try stage.renderSnapshotPNG(atSeconds: sec, to: URL(fileURLWithPath: outPath))
            print("Saved snapshot t=\(sec)s -> \(outPath)")
        } catch {
            fputs("Snapshot error at t=\(sec)s: \(error)\n", stderr)
            exit(1)
        }
    }
    exit(0)
}

// Mode 3: Quick launch without splash animation
if noSplashFlag {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let launcher = AppLauncher(cfg: cfg, configPathOverride: configOverride, forceDebugLog: debugFlag)
    let ok = launcher.launchIfNeeded(showErrorAlert: true)
    if ok {
        launcher.activateAntigravityWindow()
    }
    exit(ok ? 0 : 1)
}

// Mode 4: Standard 4-Act Neon Splash Launcher
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let launcher = AppLauncher(cfg: cfg, configPathOverride: configOverride, forceDebugLog: debugFlag)
let delegate = SplashAppDelegate(cfg: cfg, launcher: launcher)
app.delegate = delegate
app.run()
