# 第三方组件与许可声明

本项目（Windows TTB / TaskbarClear）的原创代码、脚本与文档以 GNU GPL v3.0 发布，见根目录 [LICENSE](LICENSE)。以下第三方内容保留其原有版权与许可；本项目与 TranslucentTB 官方不存在隶属、赞助或背书关系。

## TranslucentTB

- 上游项目：<https://github.com/TranslucentTB/TranslucentTB>
- 许可：GNU General Public License v3.0，上游许可全文位于 `third_party/TranslucentTB/LICENSE.md`（与本项目根目录 `LICENSE` 相同）
- 作者与贡献者：Charles Milette 及 TranslucentTB 贡献者，版权归各原作者所有

### 运行时组件 `bin/ExplorerTAP.dll`

TaskbarClear 通过官方 `ExplorerTAP.dll` 导出的 `InjectExplorerTAP` 注入 explorer，并调用其 `ITaskbarAppearanceService` 接口。该 DLL 不是本项目重新编译的产物，而是取自 TranslucentTB **2026.4** 官方便携版，未修改字节。

| 项目 | 值 |
|---|---|
| 上游发布标签 | `2026.4` |
| 发布页 | <https://github.com/TranslucentTB/TranslucentTB/releases/tag/2026.4> |
| 发布资产 | `TranslucentTB-portable-x64.zip` |
| 资产大小 | 1,814,061 字节 |
| 资产 SHA-256 | `7c0007cc1a1a1f6a3124fee3551fc3653a301d3162aeba78ed9ecf4cdd16aea3` |
| `ExplorerTAP.dll` 大小 | 575,920 字节 |
| `ExplorerTAP.dll` SHA-256 | `ee4051d9e1805dc9b940caa77816423f9cba31a9f9b5ea51db840405d365d19c` |
| Authenticode | `Valid`，签名者主题 `CN=Charles Milette, O=Charles Milette, L=Greenfield Park, S=Québec, C=CA` |

`bin/ExplorerTAP.dll` 与 `third_party/TranslucentTB-portable-x64/ExplorerTAP.dll` 的 SHA-256 完全相同。

### 官方便携版参考文件 `third_party/TranslucentTB-portable-x64/`

该目录由上述官方发布压缩包解出，共 8 个文件，逐一与官方 zip 内容比对 SHA-256 全部一致。它作为研究/对照的参考包随仓库保存；TaskbarClear 只直接使用 `bin/ExplorerTAP.dll`，不会启动这里的 `TranslucentTB.exe`。

| 相对路径 | 大小（字节） | SHA-256 |
|---|---:|---|
| `Assets/SplashScreen.jpeg` | 163,489 | `2e18f60892b528de45b01a79dd07c45cbf5760539663f5fea74115dedb137cc4` |
| `Assets/SplashScreen.scale-400.jpeg` | 206,597 | `4c9634ac99ef09ba7a503e269c6fe388323d9c20627e04c5db339bbf5ca3b738` |
| `ExplorerHooks.dll` | 209,160 | `9afebe704d118eba5dd8427205fbf3109c593c54cacabd70337d9ded75cdd6b2` |
| `ExplorerTAP.dll` | 575,920 | `ee4051d9e1805dc9b940caa77816423f9cba31a9f9b5ea51db840405d365d19c` |
| `ProgramLog.dll` | 447,720 | `63e3c025e75979a21324d3eb418b214e1573cfc8909d87f8c1c105057a4215c4` |
| `resources.pri` | 115,840 | `e3a68bce5234747e6a62f56c103ca3f75771cec527e630a09c6415e8fae75db5` |
| `TranslucentTB.exe` | 900,672 | `917dd2a8440c9a2c9ea7af3acc34161112e6a1683668f6920a7f4610cbeae5dd` |
| `Xaml.dll` | 1,128,400 | `ccb7a7f61c7975868bccf01edf67cedf8a7b03342f26a1069652d08c109266af` |

`TranslucentTB.exe` 的文件版本为 `2026.4.0.05bbdf5`，其 Authenticode 签名验证为 `Valid`，签名者同样为 Charles Milette。

### 上游源码快照 `third_party/TranslucentTB/`

- 来源：`https://github.com/TranslucentTB/TranslucentTB.git` 的 `release` 分支。
- 快照提交：`62276f0d1b43be03ada0ae90063f2cb95a74c2f3`（`Update store-listing.csv`）。
- 对应关系：标签 `2026.4` 指向 `05bbdf57c8a185bfbb44e5f11457e45365994e82`；本地快照是该标签之后的一个提交，差异仅 `store-listing.csv`。2026-12-23 核对时，本地 `release` 与远端同名分支均为上述 `62276f0` 提交，工作树干净。
- 处理方式：仅移动目录位置，移除嵌套 `.git` 后作为普通源码树随主仓库分发；没有修改文件内容。暂存后的 `third_party/TranslucentTB` 子树对象与上游该提交的 Git 树对象 `4df3d03434aa9e350717a5407290db94b94c123c` 完全一致（含文件权限位与原始 blob，`store-listing.csv` 的 CRLF 字节按上游原样保留）。上游目录内仍保留 `LICENSE.md`、`README.md` 及项目自身的构建配置。
- 用途：作为理论分析与实现对照资料。本仓库不包含重新编译该 C++/WinRT 工程所需的完整工具链，也不修改上游代码；GPL-3.0 允许按其条款分发与修改，任何再分发仍应遵守 GPL-3.0。

## 许可文本

GNU GPL v3.0 要求随分发提供对应许可文本。根目录 `LICENSE` 与上游 `LICENSE.md` 内容一致；您也可以从 <https://www.gnu.org/licenses/gpl-3.0.html> 获取官方版本。

TaskbarClear 原创部分同样选择 GPL-3.0，以便与所调用、分发和注入的 GPL 组件保持一致。若需商业授权或其他许可安排，请咨询相关权利人；本项目不提供任何担保，详见许可文本。
