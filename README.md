# ✨ Antigravity Neon Launcher & Nebula Logo

专为 **Google Antigravity** 打造的跨平台（**Windows** & **macOS**）**60fps/120fps 四幕电影感霓虹手写启动器** + **Gemini 星云蓝紫动态流光 Logo 无损注入器**。

* **全平台原生**：Windows 采用轻量级 WPF (`.NET 4.x`)，macOS 采用纯原生 Swift (`AppKit + CoreAnimation`)，支持 Apple Silicon & Intel 与高刷屏。
* **开箱即用**：所有名字、问候文案、代理端口、路径、流光配色均已抽取到 [`config.ini`](./config.ini)，**修改文本保存即生效，无需安装 Visual Studio / Xcode 或重新编译代码**。
* **零文件篡改**：客户端内的彩色呼吸流光 Logo 采用纯内存原地 SVG `<defs>` 着色，**不修改 Antigravity 任何安装文件**，100% 兼容官方自动更新与第三方汉化包（不触发哈希校验报错），兼容 React 路由切换与设置页。
* **零后台常驻**：流光 Logo 注入器在客户端加载完成后数秒内自动退出，零后台内存占用。

---

## 🎬 效果一览

启动器包含四幕无缝衔接的 GPU 加速动画（也可打开 [`demo/preview.html`](./demo/preview.html) 直接在浏览器里在线预览时间轴与效果）：

1. **第一幕 · 初见**：`Hello <你的英文名>` 流光斜体手写 + Google 四色动态弧线下划线。
2. **第二幕 · 苏醒**：按早 / 中 / 下午 / 晚 / 深夜自动切换的毛笔书法问候（如 `早上好  旅人`、`夜深了  旅人`）+ 随机灵感短句。
3. **第三幕 · 绽放**：60fps 丝滑多层荧光笔触实时手写 `antigravity`，伴随笔尖光球与零重力星尘粒子，收笔后 55 颗光粒沿弧线汇聚成反重力星云拱门。
4. **第四幕 · 启航**：星云拱门 Logo + `让灵感  挣脱重力`（`BEYOND GRAVITY  BEYOND LIMITS`），并在后台自动探测 Antigravity 主窗口就绪后平滑溶解切入主界面。
   > 💡 **随时跳过**：动画播放期间按 `Esc` / `Space` / `Enter` 或**鼠标左键单击屏幕**，即可瞬间加速淡出并直接唤起客户端。

---

## 🚀 快速开始

### 🪟 Windows 版（三步上手）

### 第一步：下载并放置目录
将本项目文件夹下载/解压到任意固定位置（例如 `D:\Tools\antigravity-neon-launcher`）。

### 第二步：修改 `config.ini` 个性化内容
用记事本或任意编辑器打开 [`config.ini`](./config.ini)，把名字和代理改成你自己的即可：

```ini
# 1. 改成你自己的英文/中文称呼
user_name_en = YourName
user_name_zh = 你的名字

# 2. 如果你需要走本地代理（如 Clash / v2rayN），填上代理地址；不需要代理请留空！
proxy_url = http://127.0.0.1:7890

# 3. Antigravity 安装路径（留空会自动识别默认路径 %LOCALAPPDATA%\Programs\antigravity\Antigravity.exe）
antigravity_exe =
```

### 第三步：运行或创建桌面快捷方式
* **直接体验动画（不启动客户端）**：双击 **`preview-splash.bat`**。
* **正式启动（四幕开场动画 + 启动客户端 + 动态彩色 Logo）**：双击 **`AntigravityNeonLauncher.exe`**。
* **一键生成桌面 & 开始菜单快捷方式**：右键 `install-shortcut.ps1` -> **使用 PowerShell 运行**（或在终端执行 `powershell -ExecutionPolicy Bypass -File .\install-shortcut.ps1`）。
* **无开场动画极速启动（仅代理 + 动态流光 Logo）**：双击 **`quick-launch-no-splash.bat`**。

---

### 🍎 macOS 原生版

本项目现已提供纯原生 **Swift (AppKit + CoreAnimation)** 打造的 macOS 版本，**无需 Node.js 与完整 Xcode**，一键安装、一键彻底卸载、零系统污染：

```bash
cd macos
bash install.sh      # 自动编译并安装到 /Applications/Antigravity Neon.app
bash uninstall.sh    # 一键干净卸载（支持 --purge 同时清理用户配置）
```

> 也可以直接在 Finder 中双击 `macos/Install.command` 完成安装，详细说明与 FAQ 请参阅 [**`macos/README.md`**](./macos/README.md)。

---

## ⚙️ `config.ini` 完整配置项说明

所有配置修改后**立即生效**，无需重新编译：

| 配置项 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `user_name_en` | `Explorer` | 第一幕英文称呼，默认拼接为 `Hello Explorer` |
| `user_name_zh` | `旅人` | 第二幕中文称呼，按当前时间自动拼接为 `早上好  旅人` / `夜深了  旅人` 等 |
| `greeting_en` | *(留空)* | 直接自定义第一幕完整英文句子（填写后覆盖 `Hello <user_name_en>`） |
| `greeting_zh_override` | *(留空)* | 直接固定第二幕完整中文主标题（填写后不再按时段切换） |
| `ending_title_zh` | `让灵感  挣脱重力` | 第四幕收尾中文主标语 |
| `ending_subtitle_en` | `B E Y O N D ...` | 第四幕收尾英文副标语 |
| `day_quotes` | 多句内置短句 | 白天（05:00–22:00）随机灵感短句，用竖线 `\|` 分隔多句 |
| `night_quotes` | 多句内置短句 | 深夜（22:00–05:00）随机灵感短句，用竖线 `\|` 分隔多句 |
| `speed_scale` | `1.0` | 动画时长倍率：`1.0` 标准节奏，`0.85` 轻快模式，`1.2` 慢速欣赏 |
| `preview_only` | `false` | 设为 `true` 时仅播放动画，不启动 Antigravity |
| `enable_logo_inject` | `true` | 是否在客户端内自动挂载动态呼吸流光 Logo（依赖 Node.js 18+） |
| `antigravity_exe` | *(自动探测)* | 自定义 `Antigravity.exe` 绝对路径；安装在默认位置时留空即可 |
| `proxy_url` | *(留空)* | 本地 HTTP 代理地址，例如 `http://127.0.0.1:7897`；直连用户请留空 |
| `node_exe` | *(自动探测)* | 自定义 `node.exe` 路径；已加入系统 `PATH` 时留空即可 |
| `debug_port` | `19222` | 本地回环调试端口，用于窗口就绪检测与流光 Logo 注入 |
| `extra_args` | *(留空)* | 附加给 `Antigravity.exe` 的其他命令行参数 |
| `logo_colors` | `#00f2fe, #4facfe, ...` | 客户端内动态 Logo 的渐变色序列（逗号分隔十六进制颜色） |
| `logo_rotate_ms` | `8000` | 客户端内 Logo 流光旋转一周的时间（毫秒） |
| `logo_breath_ms` | `3600` | 客户端内 Logo 呼吸悬浮周期（毫秒） |

### 命令行参数支持
`AntigravityNeonLauncher.exe` 也支持命令行参数快捷覆盖：
* `AntigravityNeonLauncher.exe --preview`（或 `-p`）：仅预览四幕开场动画，不启动客户端。
* `AntigravityNeonLauncher.exe --fast`（或 `-f`）：以 `0.85x` 轻快倍率播放动画。

---

## 🛠️ 环境要求与二次开发重新编译

### 运行环境
* **Windows**：Windows 10 / Windows 11（内置 .NET Framework 4.x WPF，无需额外安装运行时即可运行 `AntigravityNeonLauncher.exe`）。
  * **Node.js（Windows 可选，推荐）**：**Node.js 18 或更高版本**（利用内置原生 `WebSocket` 实现客户端内动态流光 Logo 挂载）。如果电脑未安装 Node.js，开场动画与客户端启动依然完全正常工作，只是客户端内部保持原版单色 Logo。
* **macOS**：macOS 12+（Apple Silicon & Intel），仅需系统命令行工具 `swiftc`（`xcode-select --install`），**无需 Node.js**，原生支持四幕高刷动画与流光 Logo 注入。详见 [`macos/README.md`](./macos/README.md)。

### 如何修改 C# 源码并重新编译？
本项目完全使用 **Windows 系统自带的 .NET Framework 编译器 (`csc.exe`)**，**不需要**安装庞大的 Visual Studio 或 .NET SDK！

如果你修改了 [`src/AntigravityNeonWrite.cs`](./src/AntigravityNeonWrite.cs) 或图标生成代码 [`src/IconGen.cs`](./src/IconGen.cs)，只需在项目根目录打开 PowerShell 运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
1 秒即可重新生成 `antigravity-neon.ico` 与 `AntigravityNeonLauncher.exe`。

---

## 📁 目录结构

```text
antigravity-neon-launcher/
├── AntigravityNeonLauncher.exe   # 主程序：四幕霓虹手写启动器（双击即用）
├── config.ini                    # 核心配置文件（改名字、改文案、改代理都在这里！）
├── inject-logo.mjs               # 客户端内 Gemini 星云流光 Logo 零常驻挂载脚本
├── install-shortcut.ps1          # 一键在桌面和开始菜单创建快捷方式
├── preview-splash.bat            # 纯预览模式（只看动画，不启动客户端）
├── quick-launch-no-splash.bat    # 无开场动画快速启动（仅代理 + 动态彩色 Logo）
├── build.ps1                     # 零依赖一键编译脚本（调用 Windows 内置 csc.exe）
├── antigravity-neon.ico          # 星云流光拱门图标
├── fonts/                        # 内置开源中文字体（无需安装到系统即可渲染书法效果）
│   ├── ma-shan-zheng.ttf         # 马善政毛笔楷书 (SIL OFL 1.1)
│   └── LXGWWenKai-Light.ttf      # 霞鹜文楷 Light (SIL OFL 1.1)
├── demo/
│   └── preview.html              # 纯前端复刻版动效演示页（浏览器双击打开即可预览）
├── macos/                        # macOS 原生 Swift 版本（一键编译/安装/卸载，零 Node 依赖）
│   ├── README.md                 # macOS 详细使用与卸载文档
│   ├── build.sh / install.sh / uninstall.sh
│   ├── *.command                 # Finder 双击安装/卸载/预览/极速启动入口
│   └── src/                      # Swift 原生源码（AppKit + CoreAnimation + 原生 CDP 注入）
└── src/
    ├── AntigravityNeonWrite.cs   # WPF 四幕霓虹手写启动器完整 C# 源码
    └── IconGen.cs                # 高清多尺寸 .ico 图标生成器源码
```

---

## ❓ 常见问题 (FAQ)

1. **为什么启动后开场动画正常，但进入 Antigravity 后里面的 Logo 没有变成彩色流光？**
   * 请确认已安装 **Node.js v18+**（在终端运行 `node -v` 查看版本，低于 v18 没有原生全局 `WebSocket`）。
   * 请确认启动前**已完全退出**正在运行的旧 Antigravity 进程（如果旧进程在没有 `--remote-debugging-port=19222` 的情况下已经运行，新启动的进程会直接复用旧窗口）。
   * 如需排查注入日志，可在 `config.ini` 末尾加一行 `debug_log = true`，运行后会生成 `inject-debug.log`。

2. **不想要每次启动都看 8 秒开场动画，只想保留代理和彩色动态 Logo 怎么办？**
   * 直接使用目录里的 **`quick-launch-no-splash.bat`** 启动，或者把 `config.ini` 里的 `speed_scale` 调小（如 `0.6`），也可以在动画出现时随手点一下鼠标左键立即跳过。

3. **字体商用与开源协议？**
   * 项目代码采用 [MIT License](./LICENSE) 开源；内置字体 `Ma Shan Zheng` 与 `LXGW WenKai` 均遵循 [SIL Open Font License 1.1](https://openfontlicense.org/) 开源字体协议。

---

## 🙏 致谢

* 感谢 [@147phoenix](https://github.com/147phoenix) 贡献了完整的原生 Swift macOS 移植版本（PR #1）。
