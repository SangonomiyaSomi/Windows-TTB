# Windows 11 任务栏透明：TranslucentTB 原理与“零常驻进程”方案验证

- 实验日期：2026-12-09（2026-12-23 整理发布时更新了目录路径与当前构建信息）
- 实验机：Windows 11 专业版 10.0.26300（x64），单显示器 3200×2000，深色主题，系统“透明效果”关闭（EnableTransparency=0）
- 源码：`TranslucentTB/TranslucentTB` 的 `release` 分支，提交 `62276f0d1b43be03ada0ae90063f2cb95a74c2f3`（位于 `third_party/TranslucentTB`，不含嵌套 `.git`）
- 二进制：TranslucentTB release **2026.4**（portable-x64）中的官方 `ExplorerTAP.dll`，现位于 `bin/ExplorerTAP.dll`
- 结论先行：**可以做到**。任务栏透明由 explorer 进程内的 XAML 视觉树实现，不需要常驻进程；本项目交付的 `TaskbarClear.exe` 就是一次性注入工具。

> 文档状态：下文视觉、注入、重启与时序数据来自 2026-12-09 的原始实验构建及其截图记录。整理发布时保留核心流程，仅加强命令行参数校验、修正 DLL 错误码捕获、更新脚本路径/编码并重新编译；没有在自动流程中重放会改动桌面的视觉或重启实验。原始截图未随仓库分发，下文仅保留文件名作为实验记录索引。

---

## 1. 问题与目标

原始需求要点：

- 想弄清 TranslucentTB 的工作原理；
- 想在不常驻进程的前提下让 Win11 任务栏透明；
- 现用 TranslucentTB 时，重启 explorer 后偶发失效、需要手动重启；
- 希望尽量减少后台进程数。

因此要回答三件事：TTB 怎么做的、为什么它必须常驻、能不能去掉常驻进程。

---

## 2. TranslucentTB 的原理

### 2.1 两条技术路线

TTB 按任务栏实现类型分流：

| 任务栏类型 | 手段 | 适用系统 |
|---|---|---|
| `TaskbarType::XAML` | 注入 explorer，改 XAML 元素的 `Fill` | Win11 22H2 及以后 |
| `TaskbarType::Legacy` | 对 `Shell_TrayWnd` 调 `SetWindowCompositionAttribute` | Win10 / 旧版 Win11 |

本机是 XAML 任务栏（explorer 已加载 `Taskbar.dll`、`Taskbar.View.dll`、`Windows.UI.Xaml.dll`），所以真正起作用的是前者。

### 2.2 第一步：把代码送进 explorer

`ExplorerTAP/api.cpp` 的 `InjectExplorerTAP(hwnd, iid, ppv)` 流程：

1. `TaskbarAppearanceService::InstallProxyStub()`：登记代理/存根（`CoRegisterClassObject` + `CoRegisterPSClsid`），让跨进程 COM 调用能编组；
2. `OpenProcess` + `DetourFindRemotePayload(EXPLORER_PAYLOAD)` 检查 explorer 里是否已有 TTB 的 payload；
3. 没有则 `DetourCopyPayloadToProcess(proc, EXPLORER_PAYLOAD, &content /*0xDEADBEEF*/, 4)` 把 payload 写进 explorer；
4. `SetWindowsHookEx(WH_CALLWNDPROC, CallWndProc, 本模块, tid)` + `SendNotifyMessage(hwnd, WM_NULL, 0, 0)`，借窗口消息把 DLL 载入 explorer；
5. 等待命名事件 `TTBTAP_Ready`（release 版超时 35 秒）；
6. `GetActiveObject(CLSID_TaskbarAppearanceService)` → 校验 `TAP_API_VERSION`（=4，不符返回 `0x80070491`）→ `QueryInterface` 拿到服务接口。

关键常量：

- `EXPLORER_PAYLOAD` GUID：`{F5E0B1A9-9D5D-4EB3-8F6D-1F4D43D7CD0E}`
- TAP Site CLSID：`{31213658-fd16-4328-b5e2-ed2903adbd2d}`
- 服务 CLSID：`{50e9ab23-97b4-4dba-8f44-5cd342f30b78}`
- 服务 IID：`{5bcf9150-c28a-4ef2-913c-4c3ea2f5ead0}`
- 连接名：`VisualDiagConnection<N>`，每 500 ms 重试一次、最多 60 次（`tapsite.cpp`）

注入后由 `InitializeXamlDiagnosticsEx` 加载 XAML 诊断通道；注释明确说它会让 DLL 在 explorer 里**永久驻留（pin）**，直到 explorer 退出。

### 2.3 第二步：在 explorer 内定位“任务栏背景”元素

`ExplorerTAP/visualtreewatcher.cpp` 用 XAML Diagnostics 的 `AdviseVisualTreeChange` 订阅可视树变化，匹配条件：

- `type == L"Taskbar.TaskbarFrame"`
- `name == L"BackgroundFill"`（背景填充）或 `L"BackgroundStroke"`（那条细线/描边）
- 通过父链 `FindParent(L"TaskbarFrame", ...)` 关联到具体任务栏

注意它是在**后台线程**调用 `AdviseVisualTreeChange` 的（源码注释：避免 UI 线程挂起，回调会自动切回 UI 线程）。

### 2.4 第三步：替换 Fill

explorer 内的 `TaskbarAppearanceService` 用 `RegisterActiveObject`（`ACTIVEOBJECT_STRONG`）暴露在 ROT 里，方法顺序（`ITaskbarAppearanceService.idl`）：

1. `SetTaskbarAppearance(HWND, TaskbarBrush, UINT colorABGR)`
2. `SetTaskbarBlur(HWND, UINT color, FLOAT blurAmount)`
3. `ReturnTaskbarToDefaultAppearance(HWND)`
4. `SetTaskbarBorderVisibility(HWND, BOOL)`
5. `RestoreAllTaskbarsToDefault()`
6. `RestoreAllTaskbarsToDefaultWhenProcessDies(DWORD pid)`
7. `KillExplorerWhenPackageUninstalls(LPCWSTR)`

`SetTaskbarAppearance` 里根据 `TaskbarBrush` 枚举（`Acrylic=0`、`SolidColor=1`）创建：

- `SolidColorBrush`（纯色，alpha=0 即完全透明）；
- `AcrylicBrush`，且 `BackgroundSource = Backdrop`（源码注释：任务栏窗口本身是透明的，用 Backdrop 仍能显示背后内容，失焦也不变）——若用 HostBackdrop 会跟随窗口失焦变灰。

最后 `info->background.control.Fill(newBrush)` 完成替换。另有 `windowscodecs`/合成器动手的“真模糊” `XamlBlurBrush`（composition `GaussianBlur`），走 `SetTaskbarBlur`。

### 2.5 常驻进程到底在负责什么

TTB 主进程不直接画任务栏，它的价值在“**什么时候**重新调用上面那些 COM 方法”：

- 用 `SetWinEventHook` 监听窗口创建/销毁、前台窗口切换、Aero Peek、Start/TaskView 可见性；
- 按显示器分别维护状态（多显示器各有 `Shell_SecondaryTrayWnd`）；
- 监听 explorer 退出/启动，在新 explorer 里重新注入并重设外观；
- “最大化时恢复不透明”“开始菜单打开时不透明”这类**动态规则**；
- 退出时调用 `RestoreAllTaskbarsToDefaultWhenProcessDies(pid)` 收拾现场；
- Win10 路径下还装 `ExplorerHooks.dll` 去 detour `SetWindowCompositionAttribute`，防止别的程序覆盖外观。

一句话：**透明本身是 explorer 内的静态属性；常驻进程只是“状态机 + 重放器”。** 我们要去掉的就是这个重放器。

### 2.6 为什么它重启 explorer 后会偶发失效

按源码看，最可能的原因（推测，未逐条复现）：

1. 注入与 XAML 初始化存在时序竞争：TTB 在 explorer 刚起来时就注入，`TaskbarFrame` 可能尚未创建，订阅落空；
2. ROT 里残留上一个 explorer 的服务注册/失效引用，`GetActiveObject` 拿到旧对象；
3. `TTBTAP_Ready` 事件、payload 检查等状态跨进程，异常退出后可能不一致；
4. 重注入后 Fill 被 explorer 自身的主题刷新覆盖。

这些都属于“长驻 + 增量更新”架构的固有复杂度。一次性工具每次都是全新进程，天然绕开 1、2、3 的残留状态——这也是本方案在“可靠性”上反而更简单的原因。

**2026-12-09 实测补充**：第 1 条已被证实。杀掉 explorer 后 0.8 秒就注入，`InjectExplorerTAP` 在 30.7 秒后返回 `0x800401E3`（服务未注册）；而等新 explorer 的任务栏 XAML island 出现（实测约 10 秒）后再注入，25~35 ms 即返回 `S_OK`。原因在 `tapsite.cpp`：`InitializeXamlDiagnosticsEx` 失败后用 `VisualDiagConnectionN` 重试 60 次 × 500 ms（约 30 秒）后 `SetEvent`，调用方 `api.cpp` 的 `GetActiveObject` 拿不到服务，于是返回 `REGDB_E_CLASSNOTREG`。`TaskbarClear` 的 `restart` 模式因此改为“等 XAML island 出现再注入”，失败再重试（见 §3.3）。

---

## 3. 本机实测

### 3.1 先证明旧 API 在 Win11 上无效

用 `SetWindowCompositionAttribute(WCA_ACCENT_POLICY)` 对 `Shell_TrayWnd`（0x721600）分别设 `ACCENT_STATE=2`（透明渐变）与 `=3`（模糊），返回值都是 `True`，但截图与基线**逐像素一致**（原始截图 `00-baseline.png`、`01-tray-s2.png`）。

原因：Win11 任务栏内容由 XAML island（`DesktopWindowXamlSource` 子窗口）绘制，DWM 的窗口 accent 只影响窗口背景，被 XAML 的 `BackgroundFill` 完全盖住。所以必须改 XAML 的 Fill——与 TTB 的判断一致。

### 3.2 一次性注入验证

`tools/experiments/TAPOneShot.cs`（csc 编译，x64；生成的探针位于已忽略的 `artifacts/bin/`）只做四步：`LoadLibrary` `ExplorerTAP.dll` → `FindWindow("Shell_TrayWnd")` → `InjectExplorerTAP` → 通过 vtable 调 `SetTaskbarAppearance(SolidColor, 0x00000000)`。

结果：

- `InjectExplorerTAP` 返回 `S_OK`；
- `SetTaskbarAppearance` 返回 `S_OK`；
- 注入器进程退出后，explorer 模块列表里出现 `ExplorerTAP.dll`，**explorer 进程数仍为 1、没有新增任何常驻进程**；
- 截图 `20-before` → `21-tap-clear`：任务栏由不透明深色变为完全透明，图标、托盘、时钟全部保留。

### 3.3 explorer 重启实验

`taskkill /f /im explorer.exe` 后新 explorer 约 0.3 秒起来（pid 21120 → 15132），此时任务栏回到系统默认外观（截图 `40-after-explorer-restart.png`，新 explorer 尚未绘制完成时底部是白条）。重新运行注入器，约 12 ms 恢复透明（`41-reinject.png`）。

说明：注入是**会话级**的，explorer 一换就没了；恢复只需要再跑一次工具，而不是修 bug。

#### 3.3.1 restart 模式实测（2026-12-09）

`TaskbarClear.exe restart 00000000 --noline` 的流程：结束 explorer → 等新 pid（约 0.2 秒）→ 等 `Shell_TrayWnd` 属于新 pid（约 0.8 秒）→ 轮询 `EnumChildWindows` 直到出现 `Windows.UI.Composition.DesktopWindowContentBridge`（XAML island，实测 10.05~10.09 秒）→ 再等 0.5 秒 → 注入 → `SetTaskbarAppearance(SolidColor, 0x00000000)` + `SetTaskbarBorderVisibility(FALSE)` → 1.2 秒后防抖重放。

| 时序 | 结果 |
|---|---|
| 新 explorer 起来后 0.9 秒注入 | 失败：30.7 秒后 `0x800401E3`，服务未注册 |
| 起来后 2.5 / 5 / 15 / 20 秒注入 | 成功，注入 25~35 ms（不同实例的 XAML 就绪时间有差异） |
| 起来后约 10 秒（XAML island 刚出现）注入 | 成功 |
| `restart` 模式完整跑一遍（连续两次） | 14.30 秒 / 14.22 秒，退出码 0，任务栏透明且无细线（原始截图 `71-after-restart.png`） |
| 杀 explorer 后**立刻**跑 `clear`（模拟登录自启） | 程序先等 10.2 秒到 XAML island，注入一次成功，总耗时 11.3 秒 |

结论：不能靠“固定等 N 秒”，XAML 就绪时间在 2~10 秒之间浮动；以 `Windows.UI.Composition.DesktopWindowContentBridge` 子窗口出现作为门槛最稳，目前 4 次实测全部一次注入成功。

### 3.4 其他验证

- **重复注入安全**：同一 explorer 内再次注入，`TTBTAP_Ready` 已被置位（`visualtreewatcher.hpp` 注释 “keep a hold of the event so it stays set”），等待立即返回，实测 < 20 ms；
- **无需管理员**：当前会话是 Medium 完整性（`whoami /groups` 无 S-1-16-12288/8192），同用户同会话注入成功；
- **Acrylic 可用**：`AcrylicBrush` + 0x99202020 呈半透明深色（原始截图 `30-acrylic.png`）；
- **细线可单独控制**：`SetTaskbarBorderVisibility(FALSE)` 后 `BackgroundStroke` 消失（原始截图 `31-noline.png`）；
- **可恢复默认**：`ReturnTaskbarToDefaultAppearance` 回到不透明（原始截图 `32-default.png`）。

---

## 4. 交付工具：TaskbarClear

`bin/TaskbarClear.exe`（由 `src/TaskbarClear.cs` 用 .NET Framework 4.x 的 `csc.exe` 以 x64、winexe、优化模式编译，无控制台窗口；当前构建 14,848 字节。原始实验时的未优化构建为 14,336 字节）

- 参数：`TaskbarClear.exe <mode> [AABBGGRR] [--once] [--noline] [--dll 路径]`；颜色为底层 `FromABGR` 的字节序，不是 `AARRGGBB`
- mode：`clear`（默认 00000000，SolidColor 全透明）、`acrylic`（默认 99202020）、`blur`、`default`、`border0`、`border1`、`restart`（结束并重启 explorer，等新任务栏就绪后应用 `clear`）
- 行为：先完整校验参数（非法参数直接退出，不接触 explorer/DLL）→ 等 `Shell_TrayWnd`（≤30 秒）→ 若 XAML island 尚未出现则先等它（≤30 秒）→ 注入（失败 5 秒后重试，最多 3 次）→ 设外观 → 1,200 ms 后**再应用一次**；`restart` 先完成重启再走同一流程
- 日志追加到同目录 `TaskbarClear.log`
- 依赖：同目录的 `ExplorerTAP.dll`（来自 TTB 2026.4）

中文 `.cmd` 快捷入口位于 `scripts/`，完整用法、退出码、构建与验证见根目录 [README](../README.md)。

---

## 5. 与其它方案对比

| | 系统设置“透明效果” | **TaskbarClear（本方案）** | TranslucentTB |
|---|---|---|---|
| 常驻进程 | 0（系统内置） | **0** | 1 个（+ 注入的 DLL） |
| 透明程度 | 亚克力毛玻璃 | 可全透明 / 任意 ARGB / Acrylic | 全透明 / 亚克力 / 模糊 |
| 动态规则（最大化/开始菜单/多显示器） | 无 | 无（静态，始终透明） | 完整 |
| explorer 重启 | 自动（设置持久） | 一键 `restart`（约 14 秒，自动恢复） | 通常自动，偶发失效 |
| 失败模式 | 无 | 什么都不发生（幂等，重跑即可） | 状态机卡住，需重启 TTB |
| 依赖 | 无 | ExplorerTAP.dll（第三方二进制） | 完整程序 |
| 权限 | 无 | 无 | 无 |

对用户“尽量少进程、少操心”的诉求：本方案在“零常驻”上是最优；代价是 explorer 重启后要再跑一次（一条计划任务即可自动化），以及放弃了 TTB 的动态规则。

---

## 6. 风险与限制

1. **二进制来源**：`ExplorerTAP.dll` 是 TTB 官方 release 的组件，但注入行为（`SetWindowsHookEx` + `InitializeXamlDiagnosticsEx`）与部分安全软件的“注入/劫持”启发式重合，可能被拦截；公司设备上使用前请确认合规。
2. **版本耦合**：TAP 协议版本 4 与 Win11 的 XAML 诊断接口绑定。Windows 大版本更新后若接口变化，注入会失败（日志里是 `0x80070491`），需要更新 `ExplorerTAP.dll`。
3. **explorer 重启即失效**：属预期行为，不是 bug。
4. **DLL 被锁**：注入后 `ExplorerTAP.dll` 被 explorer 持有，无法删除/覆盖；要移动整个目录，先重启 explorer。
5. **与 TTB 共存**：两者都改同一个 Fill，后调用者生效；同时装 TTB 时以 TTB 为准（它会周期重放）。
6. **固定本地路径**：登录自启与桌面快捷方式保存绝对路径；云同步或按需下载目录可能短暂锁定/挂起文件。建议把仓库放到固定的本地可写目录后再安装自启或快捷方式。

---

## 7. 文件清单

发布整理后的仓库结构如下（详细职责见根目录 `README.md`）：

```text
Windows-TTB/
├─ bin/                          TaskbarClear.exe、ExplorerTAP.dll（运行必需）
├─ src/TaskbarClear.cs           主程序源码
├─ scripts/                      中文双击入口、安装/卸载自启、创建快捷方式
├─ docs/TranslucentTB 分析报告.md  本文
├─ tools/
│  ├─ selfcheck.ps1              安全静态检查与隔离 CLI 冒烟测试
│  └─ experiments/               手工实验源码与脚本（要求 -Force，产物写入被忽略的 artifacts/）
├─ third_party/
│  ├─ TranslucentTB/             上游 release 分支快照（仅作对照，不参与主程序构建）
│  └─ TranslucentTB-portable-x64/ 官方 2026.4 发布包（参考）
├─ build.ps1                     构建脚本
├─ LICENSE / THIRD_PARTY_NOTICES.md
└─ README.md
```

原始实验的记录文件名为 `00-baseline.png`、`21-tap-clear.png`、`30-acrylic.png`、`31-noline.png`、`32-default.png`、`40-after-explorer-restart.png`、`41-reinject.png`、`50`–`52`、`70-before-restart.png`、`71-after-restart.png` 等；截图二进制未纳入发布仓库。实验脚本输出改为全主屏截图，见 `tools/README.md`。

---

## 8. 结论

1. TTB 的核心不是“画透明”，而是**往 explorer 里注入一个 TAP，改 XAML 任务栏的 `BackgroundFill.Fill`**；常驻进程只是负责在正确的时机重放这次修改。
2. Win11 上旧的 `SetWindowCompositionAttribute` 路线已被 XAML 覆盖，实测无效。
3. 去掉常驻进程完全可行：一次性注入只要十几毫秒，视觉效果与 TTB 的“全透明/亚克力”一致，且失败是幂等的（重跑即可），不存在 TTB 那种“状态机卡住”的问题。
4. 唯一需要补的自动化是“explorer 重启后重跑”。现在它被做成了**手动一键**的 `restart` 模式（约 14 秒，先等 XAML island 再注入，失败自动重试），而不是每 5 分钟轮询的守护任务——用户重启 explorer 的动机是缓解 WinUI3 拖动卡顿，按需触发更合适，也少一条计划任务。登录自启仍保留：`TaskbarClear`（登录延迟 10 秒，`clear 00000000 --noline`，会自己等 XAML 就绪）。
