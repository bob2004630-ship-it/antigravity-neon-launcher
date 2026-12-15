import AppKit
import CoreGraphics
import Foundation

struct ResolvedAntigravity {
    let appBundleURL: URL?
    let executableURL: URL
    let bundleIdentifier: String
}

final class AppLauncher {
    static let defaultBundleIdentifier = "com.google.antigravity"

    private let cfg: LauncherConfig
    private let configPathOverride: String?
    private let forceDebugLog: Bool
    private let readyLock = NSLock()
    private var _clientReady = false
    private var _launched = false
    private var _launchedPid: pid_t?

    var clientReady: Bool {
        readyLock.lock()
        defer { readyLock.unlock() }
        return _clientReady
    }

    init(cfg: LauncherConfig, configPathOverride: String? = nil, forceDebugLog: Bool = false) {
        self.cfg = cfg
        self.configPathOverride = configPathOverride
        self.forceDebugLog = forceDebugLog
    }

    private func setClientReady(_ value: Bool) {
        readyLock.lock()
        _clientReady = value
        readyLock.unlock()
    }

    func resolveAntigravity() -> ResolvedAntigravity? {
        let fm = FileManager.default
        var candidates: [String] = []

        if !cfg.antigravityApp.isEmpty {
            candidates.append(cfg.antigravityApp)
        }

        candidates.append("/Applications/Antigravity.app")
        candidates.append(fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications/Antigravity.app").path)

        if let wsUrl = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.defaultBundleIdentifier) {
            candidates.append(wsUrl.path)
        }

        for raw in candidates {
            let url = URL(fileURLWithPath: raw)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }

            if isDir.boolValue && url.pathExtension.lowercased() == "app" {
                let bundle = Bundle(url: url)
                let bid = bundle?.bundleIdentifier ?? Self.defaultBundleIdentifier
                if let exec = bundle?.executableURL, fm.isExecutableFile(atPath: exec.path) {
                    return ResolvedAntigravity(appBundleURL: url, executableURL: exec, bundleIdentifier: bid)
                }
                let fallback = url.appendingPathComponent("Contents/MacOS/Antigravity")
                if fm.isExecutableFile(atPath: fallback.path) {
                    return ResolvedAntigravity(appBundleURL: url, executableURL: fallback, bundleIdentifier: bid)
                }
            } else if !isDir.boolValue && fm.isExecutableFile(atPath: url.path) {
                return ResolvedAntigravity(appBundleURL: nil, executableURL: url, bundleIdentifier: Self.defaultBundleIdentifier)
            }
        }
        return nil
    }

    private func makeLoopbackSession() -> URLSession {
        let sc = URLSessionConfiguration.ephemeral
        sc.connectionProxyDictionary = [:]
        sc.timeoutIntervalForRequest = 0.8
        return URLSession(configuration: sc)
    }

    private func isDebugPortOpen(port: Int) -> Bool {
        guard let url = URL(string: "http://127.0.0.1:\(port)/json/list") else { return false }
        let session = makeLoopbackSession()
        let sem = DispatchSemaphore(value: 0)
        var open = false
        var req = URLRequest(url: url, timeoutInterval: 0.6)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        session.dataTask(with: req) { data, resp, _ in
            defer { sem.signal() }
            if let http = resp as? HTTPURLResponse, http.statusCode == 200, data != nil {
                open = true
            }
        }.resume()
        _ = sem.wait(timeout: .now() + 0.8)
        session.invalidateAndCancel()
        return open
    }

    private func hasVisibleWindow(forPid pid: pid_t) -> Bool {
        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        for info in infoList {
            guard let ownerPid = info[kCGWindowOwnerPID as String] as? Int32, ownerPid == pid else { continue }
            let layer = (info[kCGWindowLayer as String] as? Int) ?? 0
            if layer != 0 { continue }
            if let bounds = info[kCGWindowBounds as String] as? [String: Any],
               let w = bounds["Width"] as? Double,
               let h = bounds["Height"] as? Double,
               w >= 240, h >= 180 {
                return true
            }
        }
        return false
    }

    private func spawnInjectorDetached() {
        guard cfg.enableLogoInject else { return }
        guard let selfExec = Bundle.main.executablePath ?? CommandLine.arguments.first else { return }

        var args = ["--inject-only", "--port=\(cfg.debugPort)"]
        if let cfgPath = configPathOverride ?? cfg.loadedConfigPath {
            args.append("--config=\(cfgPath)")
        }
        if forceDebugLog || cfg.debugLog {
            args.append("--debug")
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: selfExec)
        proc.arguments = args
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
    }

    func activateAntigravityWindow() {
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: Self.defaultBundleIdentifier)
        if let app = running.first {
            app.activate(options: [.activateAllWindows])
            return
        }
        if let pid = _launchedPid, let app = NSRunningApplication(processIdentifier: pid) {
            app.activate(options: [.activateAllWindows])
        }
    }

    /// Launches Antigravity (or activates an existing instance). Returns false if Antigravity.app was not found.
    @discardableResult
    func launchIfNeeded(showErrorAlert: Bool = true) -> Bool {
        readyLock.lock()
        if _launched {
            readyLock.unlock()
            return true
        }
        _launched = true
        readyLock.unlock()

        if cfg.previewOnly {
            setClientReady(true)
            return true
        }

        guard let resolved = resolveAntigravity() else {
            setClientReady(true)
            if showErrorAlert {
                DispatchQueue.main.async {
                    let alert = NSAlert()
                    alert.alertStyle = .warning
                    alert.messageText = "未找到 Antigravity 客户端"
                    alert.informativeText = """
                    未在 /Applications/Antigravity.app 或 ~/Applications/Antigravity.app 中找到 Antigravity。

                    请在配置文件中指定 antigravity_app 路径：
                    \(self.cfg.loadedConfigPath ?? LauncherConfig.userConfigFile.path)
                    """
                    alert.addButton(withTitle: "好的")
                    alert.runModal()
                }
            }
            return false
        }

        let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: resolved.bundleIdentifier)
        if !runningApps.isEmpty {
            // Antigravity is already running. Avoid hanging 10.5s waiting for a debug port that Electron's
            // single-instance lock won't open; if the debug port is already active, refresh Logo injection.
            if cfg.enableLogoInject && isDebugPortOpen(port: cfg.debugPort) {
                spawnInjectorDetached()
            }
            setClientReady(true)
            return true
        }

        // Fresh cold start: launch executable directly so proxy environment variables are reliably inherited.
        var args: [String] = []
        if !cfg.proxyUrl.isEmpty {
            args.append("--proxy-server=\(cfg.proxyUrl)")
            args.append("--proxy-bypass-list=localhost;127.0.0.1;<local>")
        }
        // Security improvement: only open remote debugging port when Logo injection is enabled!
        if cfg.enableLogoInject {
            args.append("--remote-debugging-port=\(cfg.debugPort)")
        }
        if !cfg.extraArgs.isEmpty {
            args.append(contentsOf: LauncherConfig.splitShellArgs(cfg.extraArgs))
        }

        let proc = Process()
        proc.executableURL = resolved.executableURL
        proc.arguments = args
        proc.currentDirectoryURL = resolved.executableURL.deletingLastPathComponent()

        var env = ProcessInfo.processInfo.environment
        if !cfg.proxyUrl.isEmpty {
            env["HTTP_PROXY"] = cfg.proxyUrl
            env["HTTPS_PROXY"] = cfg.proxyUrl
            env["NO_PROXY"] = "localhost,127.0.0.1,::1"
        }
        proc.environment = env
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice

        do {
            try proc.run()
            _launchedPid = proc.processIdentifier
        } catch {
            setClientReady(true)
            if showErrorAlert {
                DispatchQueue.main.async {
                    let alert = NSAlert()
                    alert.alertStyle = .critical
                    alert.messageText = "启动 Antigravity 失败"
                    alert.informativeText = error.localizedDescription
                    alert.addButton(withTitle: "好的")
                    alert.runModal()
                }
            }
            return false
        }

        if cfg.enableLogoInject {
            spawnInjectorDetached()
            startCDPReadinessPoll(port: cfg.debugPort)
        } else if let pid = _launchedPid {
            startWindowReadinessPoll(pid: pid)
        } else {
            setClientReady(true)
        }
        return true
    }

    private func startCDPReadinessPoll(port: Int) {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            let session = self.makeLoopbackSession()
            defer { session.invalidateAndCancel() }
            guard let url = URL(string: "http://127.0.0.1:\(port)/json/list") else {
                self.setClientReady(true)
                return
            }

            for _ in 0..<40 {
                let sem = DispatchSemaphore(value: 0)
                var ready = false
                var req = URLRequest(url: url, timeoutInterval: 0.7)
                req.cachePolicy = .reloadIgnoringLocalCacheData
                session.dataTask(with: req) { data, _, _ in
                    defer { sem.signal() }
                    if let data = data, let text = String(data: data, encoding: .utf8),
                       text.contains("\"type\": \"page\"") || text.contains("\"type\":\"page\"") {
                        ready = true
                    }
                }.resume()
                _ = sem.wait(timeout: .now() + 0.9)
                if ready {
                    Thread.sleep(forTimeInterval: 0.5)
                    self.setClientReady(true)
                    return
                }
                Thread.sleep(forTimeInterval: 0.25)
            }
            self.setClientReady(true)
        }
    }

    private func startWindowReadinessPoll(pid: pid_t) {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            for _ in 0..<40 {
                if self.hasVisibleWindow(forPid: pid) {
                    Thread.sleep(forTimeInterval: 0.45)
                    self.setClientReady(true)
                    return
                }
                Thread.sleep(forTimeInterval: 0.25)
            }
            self.setClientReady(true)
        }
    }
}
