# 开发与实验工具

本目录区分**安全自检**与**会改动当前桌面的手工实验**。普通使用者只需要 [`README.md`](../README.md) 中的 `scripts\` 入口和 `bin\` 程序，不需要运行这里的实验脚本。

## 安全自检 `selfcheck.ps1`

```powershell
# PowerShell 7
pwsh -NoProfile -File .\tools\selfcheck.ps1

# 或 Windows PowerShell 5.1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\selfcheck.ps1
```

自检不会注入 explorer、不会结束/重启 explorer、不会改变任务栏。它在临时目录复制 `bin\TaskbarClear.exe` 但不复制 `ExplorerTAP.dll`，仅验证参数校验退出码以及缺少 DLL 时的退出码，随后删除临时目录。除此之外检查：

- 第一方 `.ps1` 的 UTF-8 BOM（Windows PowerShell 5.1 正确读取中文所必需）与语法解析；
- `scripts\*.cmd` 为 CRLF 且调用路径为 `%~dp0..\bin\TaskbarClear.exe`；
- 必需的运行、源码、许可与第三方文件是否存在；
- `ExplorerTAP.dll` 的固定 SHA-256、Authenticode 状态与签名者；
- 官方 portable x64 包的 8 个文件哈希；
- 第一方文本中不含旧个人路径、旧工作目录名或私有代号。

退出码 `0` 表示全部通过，`1` 表示有失败项。它不替代真实 GUI 实验：本仓库的视觉与重启数据来自 `docs\TranslucentTB 分析报告.md` 记录的原始实验；选择重构后没有在本机自动重放会重启 explorer 的脚本。

## 手工实验 `experiments/`

这些是从原研究记录整理的可复现脚本，路径已改为相对当前仓库，截图输出到仓库根目录被 `.gitignore` 忽略的 `artifacts\experiments\`，探针源码编译到 `artifacts\bin\`。要求 Windows 11 x64、Windows PowerShell 5.1 或 PowerShell 7、.NET Framework 4.x。

> **警告**：带破坏性的脚本会结束所有 explorer 进程、关闭已打开的文件资源管理器窗口，或把任务栏改成透明/亚克力；强制结束 explorer 后通常由系统自动拉起。不要在有人正在使用该桌面、存在未保存窗口或远程不受控会话时运行。脚本全部要求显式传入 `-Force` 才执行；未提供时直接以退出码 `2` 拒绝。屏幕截图是主显示器全屏，可能包含个人信息，发布前请自行检查 `artifacts\`，不要提交它。

| 脚本 | 是否改动桌面 | 用途 |
|---|---|---|
| `common.ps1` | 否 | 供其他实验点源引用：解析 `bin\`/日志/输出路径，按需编译 `TAPOneShot.cs`，全屏截图 |
| `TAPOneShot.cs` | 由调用方决定 | 最小一次性注入探针源码（.NET Framework 4.x C#）；由 `common.ps1` 或 `build.ps1 -Experimental` 编译到 `artifacts\bin\TAPOneShot.exe`，不再在源码目录保留旧 exe |
| `dump_windows.ps1` | 否（只读） | 只读列出 `Shell_TrayWnd` 前 30 个后代窗口的类名、标题、PID，用于诊断 XAML 桥 |
| `probe_swca.ps1` | 是，临时改变合成属性 | 验证 Win11 上旧 `SetWindowCompositionAttribute` 路线对任务栏无效并尝试恢复，截图 `00`–`05` |
| `probe_ready.ps1` | 是，强制重启 explorer | 旧探测：等待 `Shell_TrayWnd` 与 `DesktopWindowContentBridge`，记录时序后调用 `TaskbarClear clear --once` |
| `probe_ready2.ps1` | 是，强制重启 explorer | 旧探测：额外等待 `Windows.UI.Xaml.dll`、`Taskbar.View.dll` 加载后再调用工具 |
| `probe_ready3.ps1` | 是，强制重启 explorer | 最终采用的判定：用 `EnumChildWindows` 检查 XAML 内容桥后代；`TaskbarClear.cs` 的就绪判断据此实现 |
| `test_tap.ps1` | 是，改为透明 | 用 `TAPOneShot` 调用官方 DLL，截图 `20-before` / `21-tap-clear`，检查 explorer 中已加载模块及进程数 |
| `test_tap2.ps1` | 是，亚克力/细线/重启 | `TAPOneShot` 演示 `acrylic`、`border0`、`default`，强制结束 explorer 后显示外观丢失，再 `clear` 重新注入；截图 `30`–`41` |
| `verify_tool.ps1` | 是，恢复/透明/隐藏细线 | 依次运行 `TaskbarClear default`、`clear`、`border0`，截图 `50`–`52`，并查看 `bin\TaskbarClear.log` 与模块列表 |
| `test_restart.ps1` | 是，重启 explorer | 调用 `TaskbarClear restart 00000000 --noline`，记录退出码/耗时/PID，截图 `70-before-restart`、`71-after-restart`，查看 `bin\TaskbarClear.log` |
| `test_restart_cmd.ps1` | 是，重启 explorer | 通过 `cmd.exe /c` 调用正式入口 `scripts\重启资源管理器并应用透明.cmd`，等 22 秒后核对 explorer PID 与日志尾部 |
| `run-cmd.ps1` | 由所选 `.cmd` 决定 | 手工运行 `scripts\` 下某个 `.cmd` 并报告启动器退出码；同样要求 `-Force`，仅接受 `scripts\` 内的 `.cmd` 文件名 |

带 `-Force` 的示例（会重启 explorer，请先保存工作）：

```powershell
# 最终就绪判定探针，可复现实验记录中的时序
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\experiments\probe_ready3.ps1 -Force

# TaskbarClear restart 冒烟与截图
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\experiments\test_restart.ps1 -Force

# 只读诊断，无需 -Force
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\experiments\dump_windows.ps1
```

`TAPOneShot.exe` 是未签名的实验辅助程序，不属于发布运行时，也不再随源码提交；首次调用 `Get-TapOneShotPath` 时会按需编译。实验脚本中的旧 `probe_ready*.ps1` 仅用于保留研究过程，正常使用请直接运行 `bin\TaskbarClear.exe` 或 `scripts\` 入口，而不是这些探针。

`build.ps1 -Experimental` 同样可以把 `TAPOneShot.cs` 编译到 `artifacts\bin\TAPOneShot.exe`，供手工调用。
