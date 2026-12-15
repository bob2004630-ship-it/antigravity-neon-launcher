# 🍎 Antigravity Neon Launcher & Nebula Logo (macOS 原生版)

专为 **macOS** 打造的纯原生 **Swift (AppKit + CoreAnimation + CoreGraphics)** 移植版本，1:1 复刻 Windows 版四幕霓虹手写启动器与客户端内 Gemini 星云动态流光 Logo。

## ✨ 特性与优化

* **零第三方依赖（不需要 Node.js / Xcode 完整版）**：只需 macOS 自带的 Xcode Command Line Tools（`swiftc`）即可在数秒内编译出标准原生 `Antigravity Neon.app`（支持 Apple Silicon & Intel，适配 Retina 与 ProMotion 高刷屏）。
* **原生无损流光 Logo 注入**：内置基于 `URLSessionWebSocketTask` 的原生 CDP 注入器（自动绕过 Clash/Surge 系统代理直连 `127.0.0.1`），彻底免去 Node.js 版本兼容问题；注入脚本改用防抖 `MutationObserver`，大幅降低 IDE 内后台扫描开销；完成后自动退出，零后台常驻。
* **安全边界更清晰**：当 `config.ini` 中设置 `enable_logo_inject = false` 时，**不会**向 `Antigravity.app` 传递 `--remote-debugging-port`，改用 macOS 原生窗口列表检测主窗口就绪。
* **更快冷启动衔接**：默认在动画开播 `0.35s` 后于后台静默冷启动 Antigravity，将 Electron 冷启动耗时隐藏在开场动画之后（可在 `config.ini` 中通过 `launch_delay_sec` 调整）。
* **极易安装、极易卸载、零系统污染**：
  * 不修改 `/Applications/Antigravity.app` 任何文件；
  * 不安装任何开机自启项（LaunchAgent）；
  * 内置中文字体通过 `CTFontManagerRegisterFontsForURL(..., .process)` 仅在进程内私有加载，不污染系统字体册。

---

## 🚀 一键安装

### 方式一：终端一键安装（推荐）

```bash
cd macos
bash install.sh
```

脚本会自动完成编译、生成高清多尺寸 `.icns` 图标、本地签名，并将应用安装到 `/Applications/Antigravity Neon.app`（无写权限时自动安装到 `~/Applications`），同时初始化用户配置 `~/.config/antigravity-neon/config.ini`。

### 方式二：Finder 双击安装

直接双击 `macos/Install.command` 即可自动编译并安装。

> 💡 如果提示缺少 `swiftc`，先在终端执行一次 `xcode-select --install` 安装苹果命令行工具后重试。

---

## ⚙️ 个性化配置

安装后，直接编辑用户配置文件（保存即生效，**无需重新编译**）：

```bash
open -e ~/.config/antigravity-neon/config.ini
```

完全兼容根目录 [`config.ini`](../config.ini) 的全部配置项，并额外支持以下 macOS 可选项：

| 配置项 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `antigravity_app` | *(自动探测)* | 自定义 `Antigravity.app` 路径，默认自动查找 `/Applications/Antigravity.app` 与 `~/Applications/Antigravity.app` |
| `launch_delay_sec` | `0.35` | 动画开始后提前拉起客户端的延迟秒数（`0.0`–`8.0`；如需与 Windows 版一致可设为 `5.45`） |

**配置文件读取优先级**：
1. 命令行 `--config=/path/to/config.ini`
2. `~/.config/antigravity-neon/config.ini`（安装模式默认位置）
3. `Antigravity Neon.app` 同级目录或仓库根目录的 `config.ini`（免安装便携模式）
4. 应用包内置默认配置

---

## 🎬 使用方式

* **正式启动**：从「应用程序」、Spotlight、启动台或 Dock 打开 **`Antigravity Neon`**。
  * 动画播放期间按 `Esc` / `Space` / `Enter` 或**鼠标左键单击屏幕**即可随时快进跳过。
* **纯预览动画（不启动客户端）**：双击 `macos/preview-splash.command`，或终端运行：
  ```bash
  "/Applications/Antigravity Neon.app/Contents/MacOS/AntigravityNeonLauncher" --preview
  ```
* **无开场动画极速启动（仅代理 + 动态流光 Logo）**：双击 `macos/quick-launch-no-splash.command`，或运行：
  ```bash
  "/Applications/Antigravity Neon.app/Contents/MacOS/AntigravityNeonLauncher" --no-splash
  ```
* **其他命令行参数**：`--fast`（0.85 倍速）、`--port=<N>`、`--config=<path>`、`--debug`（日志写入 `~/Library/Caches/antigravity-neon/inject-debug.log`）。

---

## 🗑️ 一键彻底卸载

### 方式一：终端一键卸载

```bash
cd macos
bash uninstall.sh          # 交互询问是否保留配置文件
bash uninstall.sh --purge  # 彻底删除 App、缓存与 ~/.config/antigravity-neon
```

### 方式二：Finder 双击卸载 / 直接拖入废纸篓

* 双击 `macos/Uninstall.command` 按提示一键清理；
* 或直接将 `/Applications/Antigravity Neon.app` 拖入废纸篓（本应用无任何后台守护进程与系统篡改，直接删除 App 本体即停止生效，最多按需顺手删掉 `~/.config/antigravity-neon` 即可）。

---

## 🛠️ 仅编译（不安装）

如果你修改了 `macos/src/*.swift` 源码，只需运行：

```bash
cd macos
bash build.sh
```

即可在 `macos/Antigravity Neon.app` 重新生成自包含的原生应用包。

---

## 📁 目录结构

```text
macos/
├── README.md                      # macOS 版使用与卸载指南
├── build.sh                       # 零依赖一键编译（swiftc + iconutil + ad-hoc codesign）
├── install.sh                     # 一键安装到 /Applications 并初始化 ~/.config/antigravity-neon/config.ini
├── uninstall.sh                   # 一键彻底卸载（支持 --purge / --keep-config）
├── Install.command                # Finder 双击安装入口
├── Uninstall.command              # Finder 双击卸载入口
├── preview-splash.command         # 双击纯预览四幕开场动画
├── quick-launch-no-splash.command # 双击无开场动画极速启动
└── src/
    ├── main.swift                 # 入口与命令行参数分发
    ├── Config.swift               # INI 配置加载与路径解析
    ├── SplashWindow.swift         # 无边框透明置顶全屏窗体、多屏适配与鼠标穿透
    ├── NeonStageView.swift        # 60/120fps 四幕 CoreAnimation 渲染引擎
    ├── AppLauncher.swift          # Antigravity.app 拉起、代理注入与双模式就绪检测
    ├── NebulaInjector.swift       # 原生 URLSessionWebSocketTask 零常驻 CDP 流光注入器
    └── IconGen.swift              # CoreGraphics 多尺寸 .icns 图标生成器
```

---

## ❓ 常见问题

1. **为什么进入 Antigravity 后 Logo 没有变成动态流光？**
   * 请先**完全退出**（`Cmd + Q`）之前通过原版图标启动的 Antigravity 进程，再通过 `Antigravity Neon` 启动（Electron 单实例机制会导致已运行的旧实例忽略新的 `--remote-debugging-port` 参数）。
   * 若需排查日志，在 `config.ini` 中加入 `debug_log = true`，然后查看 `~/Library/Caches/antigravity-neon/inject-debug.log`。
2. **首次双击 `.command` 脚本提示“无法打开，因为无法验证开发者”？**
   * 可在终端执行 `xattr -dr com.apple.quarantine macos/` 后再双击，或直接在终端运行 `bash macos/install.sh`。
