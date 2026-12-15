import Foundation

/// Native macOS zero-Node, zero-resident CDP injector for the Gemini Nebula animated SVG Logo.
/// Uses URLSessionWebSocketTask with proxy explicitly disabled for 127.0.0.1 loopback reliability.
final class NebulaInjector {
    private let cfg: LauncherConfig
    private let port: Int
    private let writeLog: Bool
    private let session: URLSession

    private var cacheDir: URL { LauncherConfig.cacheDir }
    private var pidFile: URL { cacheDir.appendingPathComponent("inject-logo.pid") }
    private var logFile: URL { cacheDir.appendingPathComponent("inject-debug.log") }

    init(cfg: LauncherConfig, portOverride: Int? = nil, forceDebugLog: Bool = false) {
        self.cfg = cfg
        self.port = portOverride ?? cfg.debugPort
        self.writeLog = forceDebugLog || cfg.debugLog

        let sc = URLSessionConfiguration.ephemeral
        sc.connectionProxyDictionary = [:] // Never route localhost CDP through Clash/Surge system proxies
        sc.timeoutIntervalForRequest = 3.0
        sc.timeoutIntervalForResource = 5.0
        self.session = URLSession(configuration: sc)
    }

    private func ensureCacheDir() {
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    private func log(_ msg: String) {
        guard writeLog else { return }
        ensureCacheDir()
        let ts = ISO8601DateFormatter().string(from: Date())
        let line = "[\(ts)] \(msg)\n"
        if let data = line.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: logFile.path),
               let fh = try? FileHandle(forWritingTo: logFile) {
                fh.seekToEndOfFile()
                fh.write(data)
                try? fh.close()
            } else {
                try? data.write(to: logFile)
            }
        }
    }

    private func acquireSingleInstance() {
        ensureCacheDir()
        let myPid = ProcessInfo.processInfo.processIdentifier
        if let oldStr = try? String(contentsOf: pidFile, encoding: .utf8),
           let oldPid = Int32(oldStr.trimmingCharacters(in: .whitespacesAndNewlines)),
           oldPid > 1, oldPid != myPid {
            kill(oldPid, SIGTERM)
        }
        try? "\(myPid)".write(to: pidFile, atomically: true, encoding: .utf8)
    }

    private func releaseSingleInstance() {
        let myPid = ProcessInfo.processInfo.processIdentifier
        if let curStr = try? String(contentsOf: pidFile, encoding: .utf8),
           let curPid = Int32(curStr.trimmingCharacters(in: .whitespacesAndNewlines)),
           curPid == myPid {
            try? FileManager.default.removeItem(at: pidFile)
        }
    }

    private func sanitizeUrl(_ url: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "(#|\\?)t=[^&]+") else { return url }
        let range = NSRange(url.startIndex..., in: url)
        return regex.stringByReplacingMatches(in: url, range: range, withTemplate: "$1t=<redacted>")
    }

    private func buildStopsJson() -> String {
        let colors = cfg.logoColors
        let n = colors.count
        let stops: [[String]] = colors.enumerated().map { idx, col in
            let pct = (n <= 1) ? 0 : Int(round(Double(idx) / Double(n - 1) * 100.0))
            return ["\(pct)%", col]
        }
        if let data = try? JSONSerialization.data(withJSONObject: stops),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return "[[\"0%\",\"#00f2fe\"],[\"25%\",\"#4facfe\"],[\"52%\",\"#7b61ff\"],[\"78%\",\"#9b72cb\"],[\"100%\",\"#d96570\"]]"
    }

    /// 100% in-place SVG <defs> + gradientTransform payload (React-safe, zero external DOM mutations).
    /// Improved over polling querySelectorAll('*') every 700ms: uses debounced MutationObserver + lightweight svg-only fallback.
    private func buildPayload() -> String {
        let stopsJson = buildStopsJson()
        let rotateMs = cfg.logoRotateMs
        let breathMs = cfg.logoBreathMs

        return """
        (() => {
          try {
            if (window.__agyNebulaRafId) cancelAnimationFrame(window.__agyNebulaRafId);
            if (window.__agyNebulaTimerId) clearInterval(window.__agyNebulaTimerId);
            if (window.__agyNebulaDebounceId) clearTimeout(window.__agyNebulaDebounceId);
            if (window.__agyNebulaObserver) {
              try { window.__agyNebulaObserver.disconnect(); } catch {}
            }

            const SVG_NS = 'http://www.w3.org/2000/svg';
            const STOPS = \(stopsJson);
            const ROT_MS = \(rotateMs);
            const BREATH_MS = \(breathMs);
            const activeSvgs = new Set();
            window.__agyNebulaActiveCount = 0;

            function collectSvgs(root, out, deepShadow) {
              if (!root || !root.querySelectorAll) return;
              for (const svg of root.querySelectorAll('svg')) {
                out.push(svg);
              }
              if (deepShadow) {
                for (const el of root.querySelectorAll('*')) {
                  if (el.shadowRoot) collectSvgs(el.shadowRoot, out, true);
                }
              }
              for (const frame of root.querySelectorAll('iframe')) {
                try {
                  if (frame.contentDocument) collectSvgs(frame.contentDocument, out, deepShadow);
                } catch {}
              }
            }

            function upgradeSvgInPlace(svg) {
              if (!svg) return false;
              if (svg.dataset.agyInplaceV8 === '1') return false;

              const paths = Array.from(svg.querySelectorAll('path'));
              if (paths.length === 0) return false;
              const origPath = paths[0];
              const d = origPath.getAttribute('d') || '';
              if (!d) return false;

              const r = svg.getBoundingClientRect();
              if (r.width < 14 || r.height < 14) return false;

              svg.dataset.agyInplaceV8 = '1';
              const isCompact = r.width <= 36;
              const uid = 'agy8-' + Math.random().toString(36).slice(2, 8);

              let cx = 7.8, cy = 7.5, span = 20;
              try {
                const bb = origPath.getBBox ? origPath.getBBox() : (svg.getBBox ? svg.getBBox() : null);
                if (bb && bb.width > 0 && bb.height > 0) {
                  cx = bb.x + bb.width / 2;
                  cy = bb.y + bb.height / 2;
                  span = Math.max(bb.width, bb.height) * 1.6;
                }
              } catch {}

              svg.style.overflow = 'visible';
              svg.style.willChange = 'transform, filter';
              svg.querySelectorAll('defs[data-agy-defs]').forEach(el => el.remove());

              const doc = svg.ownerDocument || document;
              const defs = doc.createElementNS(SVG_NS, 'defs');
              defs.setAttribute('data-agy-defs', '1');

              const lg = doc.createElementNS(SVG_NS, 'linearGradient');
              lg.setAttribute('id', uid + '-grad');
              lg.setAttribute('gradientUnits', 'userSpaceOnUse');
              lg.setAttribute('x1', String(cx - span * 0.55));
              lg.setAttribute('y1', String(cy - span * 0.55));
              lg.setAttribute('x2', String(cx + span * 0.55));
              lg.setAttribute('y2', String(cy + span * 0.55));

              STOPS.forEach(([off, col]) => {
                const st = doc.createElementNS(SVG_NS, 'stop');
                st.setAttribute('offset', off);
                st.setAttribute('stop-color', col);
                lg.appendChild(st);
              });

              defs.appendChild(lg);
              svg.insertBefore(defs, svg.firstChild);

              for (const p of paths) {
                p.setAttribute('fill', 'url(#' + uid + '-grad)');
                p.style.setProperty('fill', 'url(#' + uid + '-grad)', 'important');
                p.style.opacity = '1';
              }

              activeSvgs.add({ svg, lg, cx, cy, isCompact });
              window.__agyNebulaActiveCount = activeSvgs.size;
              return true;
            }

            function animateLoop(ts) {
              const t = ts || performance.now();
              const angle = ((t % ROT_MS) / ROT_MS) * 360;
              const phase = (t / BREATH_MS) * Math.PI * 2;
              const sinVal = Math.sin(phase);
              const pulse = (sinVal + 1) / 2;

              for (const item of Array.from(activeSvgs)) {
                if (!item.svg.isConnected) {
                  activeSvgs.delete(item);
                  continue;
                }
                item.lg.setAttribute('gradientTransform', 'rotate(' + angle.toFixed(1) + ' ' + item.cx.toFixed(2) + ' ' + item.cy.toFixed(2) + ')');

                if (item.isCompact) {
                  const dy = (-1.3 * sinVal).toFixed(2);
                  const sc = (1 + 0.045 * sinVal).toFixed(3);
                  const blurPx = (2.5 + 3.0 * pulse).toFixed(1);
                  item.svg.style.transform = 'translateY(' + dy + 'px) scale(' + sc + ')';
                  item.svg.style.filter = 'drop-shadow(0 0 ' + blurPx + 'px rgba(123, 97, 255, 0.52))';
                } else {
                  const dy = (-5.5 * sinVal).toFixed(2);
                  const sc = (1 + 0.035 * sinVal).toFixed(3);
                  const blurPx = (5.0 + 4.5 * pulse).toFixed(1);
                  item.svg.style.transform = 'translateY(' + dy + 'px) scale(' + sc + ')';
                  item.svg.style.filter = 'drop-shadow(0 2px ' + blurPx + 'px rgba(123, 97, 255, 0.48))';
                }
              }
              window.__agyNebulaActiveCount = activeSvgs.size;
              window.__agyNebulaRafId = requestAnimationFrame(animateLoop);
            }
            window.__agyNebulaRafId = requestAnimationFrame(animateLoop);

            let upgraded = 0;

            function isAgyArchSvg(svg) {
              const paths = Array.from(svg.querySelectorAll('path'));
              if (paths.length === 0 || paths.length > 3) return false;
              const allD = paths.map(p => p.getAttribute('d') || '').join(' ');

              if (
                allD.includes('144.248') ||
                allD.includes('89.8727') ||
                allD.includes('14.0777') ||
                allD.includes('7.79033') ||
                allD.includes('12.006 3.02')
              ) {
                return true;
              }

              const r = svg.getBoundingClientRect();
              if (r.width >= 34 && r.width <= 180 && r.height >= 28 && r.height <= 180) {
                let box = svg.parentElement;
                for (let depth = 0; depth < 4 && box; depth++) {
                  const txt = (box.textContent || '').trim();
                  if (txt.length > 0 && txt.length < 180 && /欢迎回来|我们从哪里继续|有什么可以帮|开始新对话|Welcome back|Where should we|What can I help/i.test(txt)) {
                    return true;
                  }
                  box = box.parentElement;
                }
              }
              return false;
            }

            function scan(deepShadow) {
              const svgs = [];
              collectSvgs(document, svgs, deepShadow);
              for (const svg of svgs) {
                if (svg.dataset.agyInplaceV8 === '1') continue;
                if (isAgyArchSvg(svg)) {
                  if (upgradeSvgInPlace(svg)) upgraded++;
                }
              }
            }

            const safeScan = (deep) => { try { if (document.documentElement) scan(deep); } catch {} };
            safeScan(true);

            // Debounced MutationObserver avoids burning CPU scanning every DOM node on a tight timer
            if (typeof MutationObserver !== 'undefined' && document.documentElement) {
              const scheduleScan = () => {
                if (window.__agyNebulaDebounceId) return;
                window.__agyNebulaDebounceId = setTimeout(() => {
                  window.__agyNebulaDebounceId = null;
                  safeScan(false);
                }, 260);
              };
              const obs = new MutationObserver(scheduleScan);
              obs.observe(document.documentElement, { childList: true, subtree: true });
              window.__agyNebulaObserver = obs;
            }

            // Lightweight SVG-only fallback sweep for shadow/iframe updates
            window.__agyNebulaTimerId = setInterval(() => safeScan(false), 2500);

            const allNow = [];
            collectSvgs(document, allNow, true);
            return JSON.stringify({
              ok: true,
              upgraded,
              active: activeSvgs.size,
              totalSvgs: allNow.length,
              ready: document.readyState,
              title: document.title || ''
            });
          } catch (err) {
            return JSON.stringify({ ok: false, err: err && err.message ? err.message : String(err) });
          }
        })();
        """
    }

    private let statusExpr = """
    (() => {
      try {
        return JSON.stringify({
          alive: Boolean(window.__agyNebulaRafId && window.__agyNebulaTimerId),
          active: Number(window.__agyNebulaActiveCount || 0),
          totalSvgs: document.querySelectorAll('svg').length,
          ready: document.readyState,
          title: document.title || ''
        });
      } catch (err) {
        return JSON.stringify({ alive: false, err: String(err) });
      }
    })();
    """

    private struct CDPTarget {
        let type: String
        let url: String
        let wsUrl: String
    }

    private func fetchTargets() -> [CDPTarget] {
        guard let url = URL(string: "http://127.0.0.1:\(port)/json/list") else { return [] }
        let sem = DispatchSemaphore(value: 0)
        var result: [CDPTarget] = []

        var req = URLRequest(url: url, timeoutInterval: 1.5)
        req.cachePolicy = .reloadIgnoringLocalCacheData

        let task = session.dataTask(with: req) { data, _, _ in
            defer { sem.signal() }
            guard let data = data,
                  let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                return
            }
            for item in arr {
                let type = item["type"] as? String ?? ""
                let pageUrl = item["url"] as? String ?? ""
                let ws = item["webSocketDebuggerUrl"] as? String ?? ""
                if !ws.isEmpty {
                    result.append(CDPTarget(type: type, url: pageUrl, wsUrl: ws))
                }
            }
        }
        task.resume()
        _ = sem.wait(timeout: .now() + 2.0)
        return result
    }

    private func isTargetAppPage(_ t: CDPTarget) -> Bool {
        guard !t.wsUrl.isEmpty else { return false }
        guard t.type == "page" || t.type == "webview" else { return false }
        let url = t.url
        if url.hasPrefix("devtools://") || url.hasPrefix("data:") { return false }
        return url.hasPrefix("https://127.0.0.1:")
            || url.hasPrefix("http://127.0.0.1:")
            || url.hasPrefix("https://localhost:")
            || url.hasPrefix("http://localhost:")
            || url.hasPrefix("vscode-file://")
            || url.hasPrefix("app://")
            || url.hasPrefix("file://")
    }

    private func evalInTarget(_ target: CDPTarget, expression: String, addOnNewDoc: Bool) -> [String: Any]? {
        guard let wsUrl = URL(string: target.wsUrl) else { return nil }
        let ws = session.webSocketTask(with: wsUrl)
        ws.resume()

        let sem = DispatchSemaphore(value: 0)
        let lock = NSLock()
        var done = false
        var parsedResult: [String: Any]?

        func finish(_ value: [String: Any]?) {
            lock.lock()
            defer { lock.unlock() }
            if !done {
                done = true
                parsedResult = value
                ws.cancel(with: .normalClosure, reason: nil)
                sem.signal()
            }
        }

        func sendJSON(_ obj: [String: Any]) {
            guard let data = try? JSONSerialization.data(withJSONObject: obj),
                  let text = String(data: data, encoding: .utf8) else { return }
            ws.send(.string(text)) { err in
                if err != nil { finish(nil) }
            }
        }

        func receiveLoop() {
            ws.receive { res in
                switch res {
                case .failure:
                    finish(nil)
                case .success(let msg):
                    let text: String?
                    switch msg {
                    case .string(let s): text = s
                    case .data(let d): text = String(data: d, encoding: .utf8)
                    @unknown default: text = nil
                    }
                    if let s = text,
                       let data = s.data(using: .utf8),
                       let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let id = obj["id"] as? Int, id == 3 {
                        if let resObj = obj["result"] as? [String: Any],
                           let inner = resObj["result"] as? [String: Any],
                           let strVal = inner["value"] as? String,
                           let valData = strVal.data(using: .utf8),
                           let valDict = try? JSONSerialization.jsonObject(with: valData) as? [String: Any] {
                            finish(valDict)
                            return
                        }
                        finish(["raw": s])
                        return
                    }
                    lock.lock()
                    let isDone = done
                    lock.unlock()
                    if !isDone { receiveLoop() }
                }
            }
        }

        receiveLoop()
        if addOnNewDoc {
            sendJSON(["id": 1, "method": "Page.enable", "params": [String: Any]()])
            sendJSON(["id": 2, "method": "Page.addScriptToEvaluateOnNewDocument", "params": ["source": expression]])
        }
        sendJSON(["id": 3, "method": "Runtime.evaluate", "params": ["expression": expression, "returnByValue": true]])

        if sem.wait(timeout: .now() + 3.0) == .timedOut {
            finish(nil)
        }
        return parsedResult
    }

    func runBlocking() -> Int32 {
        guard cfg.enableLogoInject else { return 0 }
        acquireSingleInstance()
        defer { releaseSingleInstance() }

        if writeLog {
            ensureCacheDir()
            let pid = ProcessInfo.processInfo.processIdentifier
            let ts = ISO8601DateFormatter().string(from: Date())
            try? "=== Start macOS Native Nebula Injector at \(ts) (pid=\(pid), port=\(port)) ===\n"
                .write(to: logFile, atomically: true, encoding: .utf8)
        }

        let payload = buildPayload()
        var stableHookedRounds = 0
        var injectCount = 0

        for round in 0..<75 {
            let targets = fetchTargets()
            if round == 0 && !targets.isEmpty {
                let summary = targets.map { "[\($0.type)] \(String(sanitizeUrl($0.url).prefix(65)))" }.joined(separator: " | ")
                log("Initial targets (\(targets.count)): \(summary)")
            }

            let appTargets = targets.filter(isTargetAppPage)
            var allReadyAndAlive = !appTargets.isEmpty

            for t in appTargets {
                let status = evalInTarget(t, expression: statusExpr, addOnNewDoc: false)
                let isAlive = (status?["alive"] as? Bool) ?? false
                let ready = (status?["ready"] as? String) ?? ""
                let totalSvgs = (status?["totalSvgs"] as? Int) ?? 0
                let isLoaded = (ready == "complete" && totalSvgs > 0)

                if !isAlive {
                    let res = evalInTarget(t, expression: payload, addOnNewDoc: true)
                    injectCount += 1
                    log("Round \(round) Injected #\(injectCount) (\(String(sanitizeUrl(t.url).prefix(60)))) -> \(res ?? [:])")
                    allReadyAndAlive = false
                } else if !isLoaded {
                    allReadyAndAlive = false
                } else if round % 6 == 0 {
                    let active = (status?["active"] as? Int) ?? 0
                    let title = (status?["title"] as? String) ?? ""
                    log("Round \(round) Verified alive: active=\(active), totalSvgs=\(totalSvgs), title=\"\(title)\"")
                }
            }

            if allReadyAndAlive {
                stableHookedRounds += 1
                if stableHookedRounds >= 6 {
                    log("=== Native Injector succeeded & exiting cleanly (zero background footprint) ===")
                    return 0
                }
            } else {
                stableHookedRounds = 0
            }

            Thread.sleep(forTimeInterval: 0.65)
        }

        log("=== Native Injector timeout exit after ~49s (injectCount=\(injectCount)) ===")
        return 0
    }
}
