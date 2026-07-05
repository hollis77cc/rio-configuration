# Rio Terminal 配置方案

> 一套开箱即用的 [Rio Terminal](https://rioterm.com/) 配置方案，基于 **Tokyo Night** 主题，适配 Windows / Linux / macOS 三大平台。

---

## 一、方案简介

[Rio](https://rioterm.com/) 是一款使用 Rust 编写、基于 WebGPU 渲染的现代化终端模拟器，具备原生级性能、跨平台一致体验与丰富的可定制能力。本仓库提供一份精心调校的 `config.toml` 配置文件及配套 Tokyo Night 主题包，克隆后即可一键应用。

### 配置亮点

| 模块 | 说明 |
|------|------|
| **主题** | 内置 5 套 Tokyo Night 变体（`TokyoNight` / `Day` / `Moon` / `Night` / `Storm`），默认启用 `TokyoNight Storm`，可在 `config.toml` 顶部一行切换 |
| **字体** | JetBrainsMono Nerd Font，字号 13，开启 `ss02` / `ss03` 连字特性，启用内置 box-drawing 字符渲染 |
| **光标** | Block 形状 + 800ms 间隔闪烁 |
| **窗口** | 1024×768 初始尺寸，内边距 8px，可按需开启透明度 / 模糊 |
| **导航** | Tab 模式 + 分屏（`use-split`），单标签时自动隐藏导航栏，非聚焦分屏半透明 0.7 |
| **面板** | 分屏边框 2px，可自定义圆角与间距 |
| **输入** | 保留 ALT 控制序列，启用 IME 光标跟随（中日文输入法友好） |
| **编辑器** | `Ctrl+Shift+,` 一键用 VS Code 打开配置文件 |
| **便捷** | 选中即复制（`copy-on-select`）、退出前确认、10000 行回滚历史 |

### 仓库结构

```
rio-configuration/
├── config.toml                 # 主配置文件
├── themes/
│   ├── TokyoNight.toml         # Tokyo Night 经典
│   ├── TokyoNight Day.toml     # 日间亮色
│   ├── TokyoNight Moon.toml    # 月亮变体
│   ├── TokyoNight Night.toml   # 深夜变体
│   └── TokyoNight Storm.toml   # 风暴变体（默认）
├── install.sh                  # Linux / macOS 一键安装脚本
├── install.bat                 # Windows 一键安装脚本
└── README.md
```

---

## 二、配置文件路径

Rio 终端在各平台读取配置的标准位置如下。安装脚本会自动将本仓库的 `config.toml` 与 `themes/` 部署到对应目录。

### 2.1 默认路径

| 平台 | 配置文件 | 主题目录 |
|------|----------|----------|
| **Windows** | `%USERPROFILE%\AppData\Local\rio\config.toml` | `%USERPROFILE%\AppData\Local\rio\themes\` |
| **Linux** | `$XDG_CONFIG_HOME/rio/config.toml`（未设置时为 `~/.config/rio/config.toml`） | `$XDG_CONFIG_HOME/rio/themes/`（未设置时为 `~/.config/rio/themes/`） |
| **macOS** | `~/.config/rio/config.toml` | `~/.config/rio/themes/` |

> 展开为绝对路径示例（假设用户名为 `alice`）：
> - Windows: `C:\Users\alice\AppData\Local\rio\config.toml`
> - Linux: `/home/alice/.config/rio/config.toml`
> - macOS: `/Users/alice/.config/rio/config.toml`

### 2.2 自定义路径

Rio 支持通过环境变量 `RIO_CONFIG_HOME` 指定自定义配置根目录，设置后配置文件与主题将改从该目录下的 `config.toml` 与 `themes/` 读取。两个安装脚本均已兼容该变量——若检测到 `$RIO_CONFIG_HOME`，则以其为部署目标。

### 2.3 热重载

Rio 会监听配置文件变化，**保存后自动重新渲染，无需重启终端**。

---

## 三、快速安装

### 3.1 前置准备

1. 安装 [Rio Terminal](https://rioterm.com/zh-hans/install)。
2. （推荐）安装 [JetBrainsMono Nerd Font](https://www.nerdfonts.com/font-downloads)，以获得图标与连字支持。
3. 克隆本仓库：

```bash
git clone https://github.com/<your-username>/rio-configuration.git
cd rio-configuration
```

### 3.2 Linux / macOS

```bash
chmod +x install.sh
./install.sh
```

脚本将自动：
- 解析目标配置目录（优先 `$RIO_CONFIG_HOME`，回退 `~/.config/rio`）；
- 备份已有 `config.toml` 与 `themes/` 至 `<目标目录>/backup-YYYYmmdd-HHMMSS/`；
- 创建软链接（优先）或复制文件（不支持软链接时回退）将本仓库配置部署到目标目录。

### 3.3 Windows

在仓库根目录下双击 `install.bat`，或在 PowerShell / CMD 中执行：

```powershell
.\install.bat
```

脚本将自动：
- 解析目标配置目录（优先 `%RIO_CONFIG_HOME%`，回退 `%USERPROFILE%\AppData\Local\rio`）；
- 备份已有 `config.toml` 与 `themes\` 至 `<目标目录>\backup-YYYYmmdd-HHMMSS\`；
- 复制本仓库配置到目标目录（Windows 普遍使用复制而非软链接，避免权限问题）。

### 3.4 切换主题

编辑 `config.toml` 顶部 `theme = "..."` 一行，在以下值之间切换即可，保存即时生效：

```toml
# theme = "TokyoNight"
# theme = "TokyoNight Day"
# theme = "TokyoNight Moon"
# theme = "TokyoNight Night"
theme = "TokyoNight Storm"
```

---

## 四、卸载 / 还原

1. 进入目标配置目录；
2. 将 `backup-<时间戳>/` 中的内容覆盖回去，或直接删除整个 `rio` 目录以恢复默认配置。

---

## 五、参考

- Rio 官方文档：<https://rioterm.com/zh-hans/docs/config>
- Tokyo Night 原始配色：<https://github.com/folke/tokyonight.nvim>
- JetBrainsMono Nerd Font：<https://www.nerdfonts.com/font-downloads>

---

> 配置仅供参考，可按个人喜好自由修改。如遇问题欢迎提 Issue。
