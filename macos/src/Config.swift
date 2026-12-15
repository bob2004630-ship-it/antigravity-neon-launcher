import Foundation

final class LauncherConfig {
    var userNameEn: String = "Explorer"
    var userNameZh: String = "旅人"
    var greetingEn: String = ""
    var greetingZhOverride: String = ""
    var endingTitleZh: String = "让灵感  挣脱重力"
    var endingSubtitleEn: String = "B E Y O N D   G R A V I T Y     B E Y O N D   L I M I T S"

    var dayQuotes: [String] = [
        "新的灵感  正在苏醒",
        "每一个想法  都是一颗星",
        "重力有界  灵感无界",
        "未知之处  皆有可能",
        "星辰就绪  灵感启航",
        "今天也值得期待",
        "重力之外  皆是可能"
    ]

    var nightQuotes: [String] = [
        "夜色正好  灵感未眠",
        "每一个想法  都是一颗星",
        "重力之外  皆是可能"
    ]

    var speedScale: Double = 1.0
    var previewOnly: Bool = false
    var enableLogoInject: Bool = true
    var launchDelaySec: Double = 0.35

    var antigravityApp: String = ""
    var proxyUrl: String = ""
    var debugPort: Int = 19222
    var extraArgs: String = ""

    var logoColors: [String] = ["#00f2fe", "#4facfe", "#7b61ff", "#9b72cb", "#d96570"]
    var logoRotateMs: Int = 8000
    var logoBreathMs: Int = 3600
    var debugLog: Bool = false

    var loadedConfigPath: String?

    static var userConfigDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("antigravity-neon", isDirectory: true)
    }

    static var userConfigFile: URL {
        userConfigDir.appendingPathComponent("config.ini")
    }

    static var cacheDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Caches/antigravity-neon", isDirectory: true)
    }

    static func resolveConfigFile(explicitPath: String?) -> URL? {
        let fm = FileManager.default
        if let raw = explicitPath, !raw.isEmpty {
            let expanded = (raw as NSString).expandingTildeInPath
            if fm.fileExists(atPath: expanded) {
                return URL(fileURLWithPath: expanded)
            }
        }

        var candidates: [URL] = [userConfigFile]

        let bundleUrl = Bundle.main.bundleURL
        let bundleParent = bundleUrl.deletingLastPathComponent()
        candidates.append(bundleParent.appendingPathComponent("config.ini"))
        candidates.append(bundleParent.deletingLastPathComponent().appendingPathComponent("config.ini"))

        if let resUrl = Bundle.main.resourceURL {
            candidates.append(resUrl.appendingPathComponent("config.ini"))
        }

        let execDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        candidates.append(execDir.appendingPathComponent("config.ini"))
        candidates.append(execDir.deletingLastPathComponent().appendingPathComponent("config.ini"))

        for url in candidates {
            if fm.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    static func resolveFontsDirectory(configFile: URL?) -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []

        if let resUrl = Bundle.main.resourceURL {
            candidates.append(resUrl.appendingPathComponent("fonts", isDirectory: true))
        }
        if let cfgDir = configFile?.deletingLastPathComponent() {
            candidates.append(cfgDir.appendingPathComponent("fonts", isDirectory: true))
        }

        let bundleParent = Bundle.main.bundleURL.deletingLastPathComponent()
        candidates.append(bundleParent.appendingPathComponent("fonts", isDirectory: true))
        candidates.append(bundleParent.deletingLastPathComponent().appendingPathComponent("fonts", isDirectory: true))

        let execDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        candidates.append(execDir.appendingPathComponent("fonts", isDirectory: true))
        candidates.append(execDir.deletingLastPathComponent().appendingPathComponent("fonts", isDirectory: true))
        candidates.append(execDir.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("fonts", isDirectory: true))

        for dir in candidates {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue {
                return dir
            }
        }
        return nil
    }

    static func load(explicitPath: String? = nil) -> LauncherConfig {
        let cfg = LauncherConfig()
        guard let url = resolveConfigFile(explicitPath: explicitPath),
              let content = try? String(contentsOf: url, encoding: .utf8) else {
            return cfg
        }
        cfg.loadedConfigPath = url.path

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix(";") || line.hasPrefix("[") {
                continue
            }
            guard let eqIdx = line.firstIndex(of: "=") else { continue }
            let key = line[..<eqIdx].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: eqIdx)...].trimmingCharacters(in: .whitespaces)

            switch key {
            case "user_name_en":
                cfg.userNameEn = val
            case "user_name_zh":
                cfg.userNameZh = val
            case "greeting_en":
                cfg.greetingEn = val
            case "greeting_zh_override":
                cfg.greetingZhOverride = val
            case "ending_title_zh":
                if !val.isEmpty { cfg.endingTitleZh = val }
            case "ending_subtitle_en":
                cfg.endingSubtitleEn = val
            case "day_quotes":
                let list = splitPipeList(val)
                if !list.isEmpty { cfg.dayQuotes = list }
            case "night_quotes":
                let list = splitPipeList(val)
                if !list.isEmpty { cfg.nightQuotes = list }
            case "speed_scale":
                if let sc = Double(val), sc >= 0.3, sc <= 3.0 {
                    cfg.speedScale = sc
                }
            case "preview_only":
                cfg.previewOnly = parseBool(val, fallback: false)
            case "enable_logo_inject":
                cfg.enableLogoInject = parseBool(val, fallback: true)
            case "launch_delay_sec":
                if let delay = Double(val), delay >= 0.0, delay <= 8.0 {
                    cfg.launchDelaySec = delay
                }
            case "antigravity_app":
                let clean = trimQuotes(val)
                if !clean.isEmpty { cfg.antigravityApp = (clean as NSString).expandingTildeInPath }
            case "antigravity_exe":
                // Ignore Windows-only .exe paths when reusing a shared config.ini on macOS
                let clean = trimQuotes(val)
                if !clean.isEmpty && !clean.lowercased().hasSuffix(".exe") && !clean.contains("\\") && cfg.antigravityApp.isEmpty {
                    cfg.antigravityApp = (clean as NSString).expandingTildeInPath
                }
            case "proxy_url":
                cfg.proxyUrl = trimQuotes(val)
            case "debug_port":
                if let p = Int(val), p > 0, p < 65536 {
                    cfg.debugPort = p
                }
            case "extra_args":
                cfg.extraArgs = val
            case "logo_colors":
                let cols = val.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                if cols.count >= 2 { cfg.logoColors = cols }
            case "logo_rotate_ms":
                if let ms = Int(val), ms >= 500 { cfg.logoRotateMs = ms }
            case "logo_breath_ms":
                if let ms = Int(val), ms >= 500 { cfg.logoBreathMs = ms }
            case "debug_log":
                cfg.debugLog = parseBool(val, fallback: false)
            default:
                break
            }
        }
        return cfg
    }

    private static func splitPipeList(_ val: String) -> [String] {
        val.split(separator: "|")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func parseBool(_ val: String, fallback: Bool) -> Bool {
        switch val.trimmingCharacters(in: .whitespaces).lowercased() {
        case "true", "1", "yes", "on": return true
        case "false", "0", "no", "off": return false
        default: return fallback
        }
    }

    private static func trimQuotes(_ val: String) -> String {
        var s = val.trimmingCharacters(in: .whitespaces)
        if (s.hasPrefix("\"") && s.hasSuffix("\"")) || (s.hasPrefix("'") && s.hasSuffix("'")) {
            s = String(s.dropFirst().dropLast())
        }
        return s
    }

    static func splitShellArgs(_ raw: String) -> [String] {
        var args: [String] = []
        var current = ""
        var quoteChar: Character? = nil
        var escaped = false

        for ch in raw {
            if escaped {
                current.append(ch)
                escaped = false
                continue
            }
            if ch == "\\" && quoteChar != "'" {
                escaped = true
                continue
            }
            if let q = quoteChar {
                if ch == q {
                    quoteChar = nil
                } else {
                    current.append(ch)
                }
            } else if ch == "\"" || ch == "'" {
                quoteChar = ch
            } else if ch.isWhitespace {
                if !current.isEmpty {
                    args.append(current)
                    current = ""
                }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty { args.append(current) }
        return args
    }
}
