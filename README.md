# Windows TTB · TaskbarClear

一个**不常驻后台进程**的 Windows 11 任务栏透明工具：运行一次，把外观写入当前 `explorer.exe` 的 XAML 任务栏，随后工具自身立即退出。

透明效果由 explorer 进程内的 XAML 属性维持，不依赖守护进程或常驻托盘图标。本项目基于对 [TranslucentTB](https://github.com/TranslucentTB/TranslucentTB) 2026.4 的分析与实验实现，与 TranslucentTB 官方无隶属关系。

> 当前仓库：<https://github.com/SangonomiyaSomi/Windows-TTB>

## 功能概览

- 一键**完全透明**、**亚克力半透明**或**恢复系统默认**外观。
- 可单独隐藏或恢复任务栏顶部 1 px 细线。
- 可选**一键重启 explorer 并恢复透明**：重启可临时缓解部分 WinUI 3 程序的拖动卡顿，随后自动重新应用“全透明 + 无细线”。
- 支持当前用户登录自启和桌面快捷方式；安装脚本**不需要管理员权限**。
- 附带源码、构建脚本、离线自检脚本，以及透明原理与实验记录。

## 系统要求

- **Windows 11 x64**（使用 XAML 任务栏的版本）。Windows 10 或旧式任务栏不适用，请使用 TranslucentTB。
- 预编译的 `TaskbarClear.exe` 是 .NET Framework 4.x 的 x64 GUI 程序，Windows 11 自带所需运行时；从源码构建需要 .NET Framework 4.x 的 `csc.exe`。
- 同一用户会话内可直接运行，无需管理员权限；管理员提权后若落在不同会话，不一定能操作原桌面会话的 explorer。

## 快速开始

```powershell
git clone https://github.com/SangonomiyaSomi/Windows-TTB.git
cd Windows-TTB
```

保持仓库目录完整，双击 `scripts\` 下的入口即可：

| 双击的脚本 | 效果 |
|---|---|
| `scripts\应用-完全透明.cmd` | 任务栏完全透明，图标、托盘和时钟保留 |
| `scripts\应用-亚克力.cmd` | 半透明深色亚克力（`0x99202020`） |
| `scripts\恢复默认.cmd` | 恢复系统默认外观 |
| `scripts\隐藏细线.cmd` / `scripts\显示细线.cmd` | 隐藏 / 恢复任务栏顶部 1 px 描边 |
| `scripts\重启资源管理器并应用透明.cmd` | 重启 explorer，待新任务栏就绪后恢复“全透明 + 无细线” |

前五种外观入口通常约 1 秒完成，其中包含一次防抖重放；结束后不会留下 TaskbarClear 进程。重启入口在后台运行，约 14 秒后生效，**会关闭所有已打开的文件资源管理器窗口**。

入口脚本实际调用的是 `..\bin\TaskbarClear.exe`，因此不要只移动 `scripts\` 或单独移动 `bin\`。

## 命令行用法

```text
.\bin\TaskbarClear.exe <mode> [AABBGGRR] [--once] [--noline] [--dll 路径]
```

`bin\TaskbarClear.exe` 必须与 `bin\ExplorerTAP.dll` 位于同一目录；或者用 `--dll` 显式指定后者路径。

### 模式

| `mode` | 作用 | 未指定颜色时 |
|---|---|---|
| `clear`（无参数时默认） | 用 `SolidColorBrush` 设置纯色外观 | `00000000`，完全透明 |
| `acrylic` | 用 `AcrylicBrush` 设置亚克力外观 | `99202020`，60% 深色 |
| `blur` | 实验性的合成器高斯模糊 | `99202020` |
| `default` | 调用 `ReturnTaskbarToDefaultAppearance` 还原 | 不使用颜色值 |
| `border0` / `border1` | 隐藏 / 恢复任务栏顶部细线 | 不使用颜色值 |
| `restart` | 结束并重启 explorer，等待新 XAML 任务栏就绪后应用纯色；默认透明 | `00000000` |

`restart` 配合 `--noline` 即“重启后恢复全透明并去掉细线”。`blur` 的可用性取决于系统与 explorer 版本，未作为稳定功能提供，建议优先使用 `clear` 或 `acrylic`。

### 颜色格式

颜色必须是 **8 位十六进制 `AABBGGRR`**，也可写成 `0xAABBGGRR`。这是底层 `ExplorerTAP` 的 `FromABGR` 字节顺序，不是 CSS 的 `#RRGGBBAA`，也不是常见文档里的 `AARRGGBB`：

- `AA`：Alpha，`00` 全透明，`FF` 不透明；
- `BB`、`GG`、`RR`：蓝、绿、红通道，**红色在最低字节**。

| 写法 | 含义 |
|---|---|
| `00000000` | 完全透明 |
| `80000000` | 50% 黑 |
| `CC1A1A1A` | 80% 深灰 |
| `99FFFFFF` | 60% 白 |
| `800000FF` | 50% 红（`AA=80, BB=00, GG=00, RR=FF`） |
| `80FF0000` | 50% 蓝（`AA=80, BB=FF, GG=00, RR=00`） |

### 选项

- `--once`：只应用一次，不进行 1.2 秒后的防抖重放；适合脚本或排错。
- `--noline`：应用外观后同时隐藏 1 px 细线；对 `acrylic`、`restart` 等模式同样生效。
- `--dll <路径>`：指定 `ExplorerTAP.dll`。默认使用可执行文件同目录的 `ExplorerTAP.dll`；自定义相对路径按当前工作目录解析。

参数会在接触 explorer 或加载原生 DLL **之前**完整校验：未知模式、未知选项、缺失的 `--dll` 值、非 8 位十六进制颜色或多余位置参数都会直接返回退出码 `2`。`default`、`border0`、`border1` 模式不使用颜色值，但若传入仍会校验格式是否为合法的 8 位十六进制。

### 示例

```powershell
# 全透明（默认）
.\bin\TaskbarClear.exe clear

# 25% 黑，带一点底色；只应用一次
.\bin\TaskbarClear.exe clear 40000000 --once

# 默认亚克力
.\bin\TaskbarClear.exe acrylic

# 只隐藏细线
.\bin\TaskbarClear.exe border0

# 还原默认外观
.\bin\TaskbarClear.exe default

# 重启 explorer 后恢复全透明并隐藏细线
.\bin\TaskbarClear.exe restart 00000000 --noline

# 使用其他位置的官方 ExplorerTAP.dll
.\bin\TaskbarClear.exe clear 00000000 --dll C:\Tools\TTB\ExplorerTAP.dll
```

### 退出码与日志

| 退出码 | 含义 |
|---|---|
| `0` | 外观设置调用返回成功 |
| `2` | 参数无效、未知模式或 COM 初始化失败 |
| `3` | DLL 路径无效、DLL 不存在或 `LoadLibrary` 失败 |
| `4` | 找不到 `InjectExplorerTAP` 导出 |
| `5` | 找不到 `Shell_TrayWnd`，或等待/重试过程中任务栏消失 |
| `6` | 注入失败：三次尝试后仍未取得有效服务接口 |
| `7` | `restart` 模式下未能等到新的 explorer 进程 |
| `8` | 外观设置调用返回失败的 `HRESULT` |

日志以 UTF-8 追加到**可执行文件同目录**的 `TaskbarClear.log`（当前布局即 `bin\TaskbarClear.log`，已被 `.gitignore` 忽略）。日志写入失败不会中断主功能。

## 等待与重试机制

XAML 任务栏在 explorer 启动后需要一段时间才可注入，新 explorer 上实测约需 10 秒。因此工具会先等待任务栏就绪，尽量减少过早注入：

1. 等待 `Shell_TrayWnd`，最长 30 秒。
2. 非 `restart` 模式下，如果 `Shell_TrayWnd` 还没有类名为 `Windows.UI.Composition.DesktopWindowContentBridge` 的后代窗口（XAML 内容桥），先等待它出现，最长 30 秒；未观察到时仍会继续尝试注入。
3. 通过 `LoadLibrary` 加载 `ExplorerTAP.dll`，调用 `InjectExplorerTAP` 取得 `ITaskbarAppearanceService`。失败后等 5 秒重试，最多 3 次；每次失败本身可能因 TAP 内部重试耗时约 30 秒。
4. 成功后应用外观；除非指定 `--once` 或使用 `default` / `border0` / `border1`，会在 1.2 秒后再次应用，以防 explorer 的主题刷新覆盖设置。

`restart` 模式的顺序更严格：结束现有 explorer → 等待新 PID（4 秒内未出现则手动启动 `explorer.exe`，总等待上限 20 秒）→ 等待属于新 PID 的 XAML 内容桥 → 短暂等待 → 按上述方式注入。历史实测一次完整 `restart` 约 14.2–14.3 秒。

更详细的源码分析、时序与原始实验结果见 [TranslucentTB 原理与“零常驻进程”方案验证](<docs/TranslucentTB 分析报告.md>)。

## 重启 explorer 与登录自启

透明是 explorer 会话级状态：explorer 重启后外观会恢复系统默认。此时再次运行 `clear` 即可；如果重启 explorer 本就是为了缓解 WinUI 3 程序拖动卡顿，直接使用 `scripts\重启资源管理器并应用透明.cmd` 一步完成。

> 重启 explorer 会关闭所有文件资源管理器窗口（已打开的文档和其他程序不受影响）。任务栏通常约 1 秒回来，透明外观在约 10–14 秒后恢复。

### 桌面快捷方式

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\创建桌面快捷方式.ps1
```

脚本会在当前用户桌面创建“重启资源管理器（恢复透明任务栏）”快捷方式，指向 `bin\TaskbarClear.exe`，参数为 `restart 00000000 --noline`，工作目录为 `bin\`。删除快捷方式即可撤销，无需管理员权限。若在具有执行策略限制的环境，可先确认策略再运行。

### 登录时自动应用

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\安装-登录自启.ps1
```

为**当前用户**注册计划任务 `TaskbarClear`：登录后延迟 10 秒运行 `clear 00000000 --noline`；若 XAML 任务栏尚未就绪，程序会自行等待并重试。脚本不请求管理员权限，并会先检查 `bin\TaskbarClear.exe` 与 `bin\ExplorerTAP.dll` 是否存在。

```powershell
# 查看任务
Get-ScheduledTask -TaskName TaskbarClear
Get-ScheduledTaskInfo -TaskName TaskbarClear

# 卸载自启任务（不改变当前外观）
powershell -ExecutionPolicy Bypass -File .\scripts\卸载-登录自启.ps1
```

计划任务保存的是 `bin\TaskbarClear.exe` 的当前绝对路径。若移动或重新克隆了仓库，请重新运行安装脚本。卸载脚本在任务不存在时会给出提示并以 `0` 退出。

## 目录结构

```text
Windows-TTB/
├─ bin/                             运行所需文件（预编译）
│  ├─ TaskbarClear.exe              主程序，由 src/TaskbarClear.cs 构建
│  └─ ExplorerTAP.dll               TranslucentTB 2026.4 的官方签名组件
├─ src/
│  └─ TaskbarClear.cs               主程序源码（C# 5 / .NET Framework 4.x）
├─ scripts/                         面向用户的双击入口与安装脚本
│  ├─ 应用-完全透明.cmd / 应用-亚克力.cmd / 恢复默认.cmd
│  ├─ 隐藏细线.cmd / 显示细线.cmd
│  ├─ 重启资源管理器并应用透明.cmd
│  ├─ 安装-登录自启.ps1 / 卸载-登录自启.ps1
│  └─ 创建桌面快捷方式.ps1
├─ docs/
│  └─ TranslucentTB 分析报告.md     原理分析、实验记录与限制
├─ tools/
│  ├─ selfcheck.ps1                 安全的静态检查 + 隔离命令行冒烟测试
│  └─ experiments/                  会改动任务栏/重启 explorer 的手工实验脚本
├─ third_party/
│  ├─ TranslucentTB/                上游 GPL-3.0 源码快照（仅供查阅，不参与主程序构建）
│  └─ TranslucentTB-portable-x64/   官方 2026.4 portable x64 发布文件（参考）
├─ build.ps1                        编译主程序（可选同时编译实验探针）
├─ LICENSE                          GPL-3.0
├─ THIRD_PARTY_NOTICES.md           第三方来源、签名、哈希与许可说明
├─ README.md
├─ .gitignore / .gitattributes
```

`third_party\TranslucentTB` 是未修改的上游快照，保留了其自身的许可证与 `.gitattributes`，不再包含嵌套 `.git`。`third_party\TranslucentTB-portable-x64` 的 8 个文件与官方发布压缩包逐字节一致。正常运行本项目只需要 `bin\` 和 `scripts\`；`third_party\` 用于溯源与研究，其中的 `TranslucentTB.exe` **不是** TaskbarClear 的运行依赖。

`artifacts/` 是 `tools\experiments` 与 `build.ps1 -Experimental` 的输出目录，已在 `.gitignore` 中忽略，不会提交到仓库。

## 构建与验证

```powershell
# 在仓库根目录执行；PowerShell 7 或 Windows PowerShell 5.1 均可
pwsh -NoProfile -File .\build.ps1

# 或者
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1

# 可选：同时在 artifacts\bin\ 下构建最小注入实验探针 TAPOneShot.exe
pwsh -NoProfile -File .\build.ps1 -Experimental

# 安全自检：不会注入 explorer、不重启资源管理器、不改变任务栏
.\tools\selfcheck.ps1
```

`build.ps1` 使用系统自带的 .NET Framework 4.x `csc.exe`，以 `/target:winexe /platform:x64 /optimize+` 从 `src\TaskbarClear.cs` 编译 `bin\TaskbarClear.exe`。`third_party\TranslucentTB` 是 C++/WinRT 的完整上游工程，本仓库不重新编译它；运行所需的 `ExplorerTAP.dll` 已从官方发布包取用并校验签名和 SHA-256。

`tools\selfcheck.ps1` 执行的检查包括：所有第一方 PowerShell 脚本可解析且带 UTF-8 BOM（兼容 Windows PowerShell 5.1 中文）、CMD 使用 CRLF 且路径指向 `..\bin`、运行文件与第三方发布文件哈希、官方 DLL 的 Authenticode 状态与签名者、第一方文本中无旧的本机绝对路径或私有代号，以及在**不带 DLL 的临时隔离副本**上验证参数错误退出码（不会加载原生 DLL 或接触 explorer）。它不替代真实桌面上的视觉/重启实验。

`tools\experiments\` 是历史手工实验与可复现排错脚本，详见 [tools/README.md](tools/README.md)。其中会改变任务栏、结束 explorer 或截屏的脚本要求显式传入 `-Force`；`dump_windows.ps1` 是只读诊断，无需 `-Force`。普通用户无需运行这些实验。

## 排错

| 现象 | 处理 |
|---|---|
| 双击提示找不到 `TaskbarClear.exe` | 保持仓库结构，确认 `bin\TaskbarClear.exe` 与 `scripts\` 位于同一项目根目录；不要单独移动脚本 |
| 双击后无反应且日志无记录 | 先看是否弹出缺文件提示；确认 `bin\TaskbarClear.exe` 与 `bin\ExplorerTAP.dll` 在同一目录且未被安全软件隔离 |
| 日志 `inject hr=0x80070491` | TAP 协议版本不匹配，通常由 Windows 更新引入；需要与当前系统匹配的新版官方 `ExplorerTAP.dll` |
| 日志 `inject hr=0x80070005` | 拒绝访问：确认 explorer 与工具运行在同一用户会话，未被更高完整性级别隔离 |
| 日志 `InjectExplorerTAP hr=0x800401E3` 且一次耗时约 30 秒 | 注入早于 XAML 就绪；工具会自动等待并重试。若三次均失败，等任务栏完全显示后再手动运行一次 |
| 日志 `invalid color ...` 或 `unknown option ...` | 检查是否为 8 位 `AABBGGRR`，以及选项拼写是否正确；非法参数不会触碰 explorer |
| 任务栏闪一下又恢复 | 可能同时有 TranslucentTB 等程序在重放自己的外观，两者会互相覆盖，只保留一个 |
| 透明后文字不易辨认 | 使用带深色底的半透明值，如 `80000000`、`99000000` 或 `clear 80000000`，而不是降低对比度的全透明 |
| 更新 `bin\ExplorerTAP.dll` 时提示被占用 | 注入后该 DLL 被 explorer 持有；重启 explorer 或注销后即可替换，工具自己的 `restart` 也只应在 DLL 已就位时使用 |

## 已知限制与安全提示

- 仅支持 Windows 11 的 XAML 主任务栏，不提供 TranslucentTB 的动态规则（最大化/开始菜单自动变化）或逐显示器规则。
- `ExplorerTAP.dll` 的注入方式（`SetWindowsHookEx` 与 XAML 诊断）可能与部分安全软件的注入启发式规则重合，可能被拦截；请仅在你有权管理的设备上使用并遵守当地与单位规定。
- `ExplorerTAP.dll` 被加载进 explorer 后通常驻留到 explorer 退出，这是 TAP 的工作原理；TaskbarClear 自身不常驻。
- TAP 协议版本与 Windows 构建相关，系统大版本更新后可能需要更新官方 `ExplorerTAP.dll`。DLL 来自官方签名发布，但本仓库无法保证未来每个 Windows 版本均兼容。
- `restart` 与实验脚本会强制结束 explorer；不要在存在未保存工作或重要资源管理器窗口时运行。
- 登录自启与快捷方式保存的是绝对路径。若把项目放在会被云同步按需挂起、频繁锁定或随目录移动的位置，可能造成文件被锁或任务失效；可将整个项目放到固定的本地路径后重新安装。

## 许可证与第三方声明

本项目原创代码、脚本与文档以 **GNU General Public License v3.0** 发布，见 [LICENSE](LICENSE)。运行时必备的 `ExplorerTAP.dll`、随附的 TranslucentTB 源码快照与官方便携包均来自 [TranslucentTB/TranslucentTB](https://github.com/TranslucentTB/TranslucentTB)，遵循 GPL-3.0，版权归其原作者与贡献者所有。

`ExplorerTAP.dll` 的 Authenticode 签名者为 Charles Milette。来源版本、发布包哈希、各文件哈希与许可说明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
