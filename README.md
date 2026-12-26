<div align="center">
  <img src="gpt-longniang-observer/assets/white-main.png" width="128" alt="银结白龙">
  <h1>白龙观察窗</h1>
  <p><strong>GPT-LongNiang-Observer</strong> · v1.7.0 · Windows 上的 Codex 桌面挂件</p>
  <p>戳一下看剩余额度，打开详情看对话用量。拖到窗口边缘，她会自己贴好。</p>
  <p>
    <a href="https://github.com/eloaor-git/GPT-LongNiang-Observer/archive/refs/heads/main.zip"><strong>下载 ZIP</strong></a>
    &nbsp; · &nbsp; <a href="#安装">安装</a>
    &nbsp; · &nbsp; <a href="#连戳十下">防御动作</a>
    &nbsp; · &nbsp; <a href="#用量怎么算">用量怎么算</a>
    &nbsp; · &nbsp; <a href="#来源与许可">来源与许可</a>
  </p>
</div>

<p align="center">
  <img src="docs/bubble.png" width="34%" alt="角色上方的额度气泡，显示剩余比例和重置倒计时">
  &nbsp;&nbsp;&nbsp;
  <img src="docs/observer.png" width="40%" alt="用量观察窗，可切换会话和日期查看 Token 统计">
</p>
<p align="center"><sub>界面示例使用模拟数据。实际额度窗口、重置时间和套餐以 Codex 返回的读数为准。</sub></p>

**白龙观察窗** 基于 [T7moris/GPT-Niang v1.3.6](https://github.com/T7moris/GPT-Niang/releases/tag/v1.3.6) Windows 版开发。这个分支加入了会话用量详情、每日 Token 图表、额度分摊估算、12 套白龙装扮和贴边动效。项目独立安装，无需预装原版或第三方主题。

## 安装

需要 Windows 桌面环境、Windows PowerShell 5.1、[Node.js 20 或更高版本](https://nodejs.org/) 和已登录的 Codex 桌面应用。Codex 命令行需支持本地插件市场和插件管理。无需运行 `npm install`，也无需在挂件里填写 API Key。

1. [下载项目 ZIP](https://github.com/eloaor-git/GPT-LongNiang-Observer/archive/refs/heads/main.zip)，**完整解压**到一个准备长期保留、当前用户可写的独立文件夹。保留 `.agents` 与 `gpt-longniang-observer` 两个目录。
2. 双击根目录的 **`安装白龙观察窗.cmd`**。安装器会检查环境、生成本机配置、向 Codex 注册本地插件，并为当前用户设置登录启动。
3. 打开 Codex 主窗口，第一次启动默认显示「银结白龙」。新建聊天后，也可选用「白龙观察窗」的 `get_codex_usage` 工具查询额度。

> 已经安装 GPT-Niang？请把本项目解压到另一个目录。两个版本使用独立的插件名、启动项和设置目录，可分别停用。若同时启动，两个挂件可能停在同一个角落，拖开即可。

## 怎么使用

| 想做什么 | 操作 |
| --- | --- |
| 看还剩多少额度 | 点一下角色。悬停气泡可延长显示时间，点气泡可收起 |
| 看哪段对话用得多 | 点气泡里的「详情」，或右键选择「用量观察窗」。在右上角切换最近的主会话，按 Esc 关闭 |
| 查看每日用量 | 切换 7、14 或 30 天，点击柱形查看当天的输入、输出、缓存和推理计数 |
| 换装和互动 | 右键「更换形象」选择装扮。气泡展开后继续戳，连戳有不同的动作和回应 |
| 定时换装 | 右键「随机换装与贴边」，选择 5、15、30 或 60 分钟。默认关闭，相邻两次会避开同一套 |
| 调整位置 | 拖近窗口边缘后松手。右键可关闭吸附和角色动效，或在「显示与位置」切换窗口跟随与桌面模式 |
| 重新打开 | 双击 `打开白龙观察窗.cmd`。若只想查当前套餐，运行 `检测套餐.cmd` |

### 白龙衣橱

**v1.7.0 新装 · 雾紫流苏**　右键角色，打开「更换形象」，选择「12 雾紫流苏」。宽松的淡紫色卫衣从一侧肩头滑落，银结流苏垂在耳边。她会托着腮慢慢呼吸，想事情时偶尔打个哈欠。

<p align="center">
  <img src="docs/tassel.png" width="86%" alt="雾紫流苏的托腮、打哈欠、犯困和喝茶四种姿势">
</p>

<p align="center">
  <img src="gpt-longniang-observer/assets/white-main.png" width="14%" alt="银结白龙">
  <img src="gpt-longniang-observer/assets/white-cloud.png" width="14%" alt="云朵披肩">
  <img src="gpt-longniang-observer/assets/white-moon.png" width="14%" alt="月泉祭司">
  <img src="gpt-longniang-observer/assets/white-deer.png" width="14%" alt="金枝白鹿">
  <img src="gpt-longniang-observer/assets/white-star.png" width="14%" alt="午夜观星">
  <img src="gpt-longniang-observer/assets/white-berry.png" width="14%" alt="草莓冬日"><br>
  <sub>银结白龙 · 云朵披肩 · 月泉祭司 · 金枝白鹿 · 午夜观星 · 草莓冬日</sub>
</p>
<p align="center">
  <img src="gpt-longniang-observer/assets/white-snow.png" width="14%" alt="初雪饺子">
  <img src="gpt-longniang-observer/assets/white-lilac.png" width="14%" alt="紫芋卫衣">
  <img src="gpt-longniang-observer/assets/white-crescent.png" width="14%" alt="弦月黑衫">
  <img src="gpt-longniang-observer/assets/white-magpie.png" width="14%" alt="双鹊衔心">
  <img src="gpt-longniang-observer/assets/white-holly.png" width="14%" alt="冬青铃铛">
  <img src="gpt-longniang-observer/assets/white-tassel.png" width="14%" alt="雾紫流苏"><br>
  <sub>初雪饺子 · 紫芋卫衣 · 弦月黑衫 · 双鹊衔心 · 冬青铃铛 · 雾紫流苏</sub>
</p>

每套装扮都有自己的表情和台词。思考时会偶尔喝茶，连戳两下会护住脑袋，第三下会举起星星。原版龙娘也保留在形象列表里。

### 连戳十下

<p align="center">
  <img src="docs/defense.gif" width="288" alt="初雪饺子连戳后举星、拉起围巾挡脸、探头、缩回并放松的动作演示"><br>
  <sub>「初雪饺子」动作预览 · 隐藏了气泡，缩短了等待时间</sub>
</p>

第 4 下，头顶的紫色弧线开始亮起。第 5 下她说「手，拿开。」第 8 下是「第八下。你选的。」第 10 下，她会用当前装扮的道具挡住脸，再偷偷探头回一句。

| 装扮 | 挡住 | 探头 |
| --- | --- | --- |
| 初雪饺子 | 等雪化了再摸。 | 这雪是绣的。 |
| 月泉祭司 | 隔着纱也看得见你。 | 真遗憾。 |
| 冬青铃铛 | 听见铃声了？ | 送客。 |
| 雾紫流苏 | 袖子里很安静。 | 因为你在外面。 |

两次点击间隔要小于 **830 毫秒**。拖动、打开菜单或点击其他控件会中断连击。她说完就会缩回去，收起气泡也会让她立刻躲好。防御时仍可查看额度，继续戳只会让她多躲一会儿。

最后一次操作挂件 **60 秒后**，她会探头看看，再放下遮挡、轻轻弹回原位。自动刷新额度不会延长防御。想保留表情切换、关掉回弹，可以在「随机换装与贴边」里关闭「角色动效」。

## 用量怎么算

- **订阅额度**来自本机 Codex 账户接口，包括可用窗口、已用比例和重置时间。其他设备使用同一账户时也会影响它。重置时间已到但还没读到新数据时，界面会显示待确认。
- **对话 Token** 来自本机主会话的计数事件。输入已包含缓存，输出已包含推理，不要重复相加。可以切换最近 10 个有计数的主会话。每日统计采用电脑本地日期，包含可读取的归档，跳过子代理。
- **会话额度消耗是分摊估算**。例如同一窗口的账户已用比例从 20% 升到 22%，这段时间某个对话占本机新增 Token 的四分之一，便给它分摊 0.5 个百分点。不同额度窗口分别计算。

模型、缓存、其他设备和日志缺失都会影响分摊结果。相邻读数间隔超过 15 分钟时重新建立基准。缺少可比较的读数时可能暂时没有估算值。请以账户接口为准，分摊值不等于官方逐会话账单。

## 本地数据与隐私

- 挂件通过本机 Codex `app-server` 读取套餐和额度。发起额度查询不会创建新对话。手动在聊天里调用工具时，当前会话会收到套餐、额度窗口和重置时间等查询结果。
- 观察窗读取 `CODEX_HOME`（默认 `%USERPROFILE%\.codex`）下的 `sessions`、`archived_sessions` 和 `session_index.jsonl`。统计模块在本机汇总计数，打开详情时读取会话标题。**分享截图前请检查会话标题**。
- `%LOCALAPPDATA%\GPTLongNiangObserver\state` 保存偏好、账户指纹、额度快照和带会话标识片段的用量汇总等。挂件不会把聊天记录或统计数据上传到本项目仓库。开启「音乐律动」时，在本机分析播放音频。
- 安装生成的 `installation.json` 和 `.mcp.json` 包含本机路径，Git 默认忽略这两个文件。反馈问题时请勿附上整个安装目录、状态目录、登录凭据或真实会话日志。

## 更新、停用与排查

本分支采用手动更新。右键「关于与更新」可打开项目主页。更新前先运行 **`停用白龙观察窗.cmd`**，再将新版完整解压到原项目目录并重新安装。使用 Git 的用户可在停用后执行 `git pull --ff-only`，再运行安装脚本。

停用会注销本分支的 Codex 插件、本地市场和登录启动项，保留偏好与程序文件。需要彻底移除时，确认停用成功，再移除本项目目录与 `%LOCALAPPDATA%\GPTLongNiangObserver`。后者可能含有自行导入的素材，请先备份需要的文件。

<details>
<summary>安装失败、看不到挂件，或者额度没有显示？</summary>

- **找不到 Node.js**。安装后重新打开终端，运行 `node --version` 确认主版本至少为 20。
- **找不到兼容的 Codex**。打开已更新的 Codex 桌面应用后重试。可通过 `CODEX_CLI_PATH` 指向支持 `plugin marketplace add`、`plugin add` 和 `plugin list --marketplace` 的 `codex.exe`。
- **看不到挂件**。先打开 Codex 主窗口，双击 `打开白龙观察窗.cmd`。计划任务注册被拒绝时，安装器会尝试使用当前用户启动文件夹中的快捷方式。
- **额度为空**。运行 `检测套餐.cmd`，确认当前登录方式提供订阅额度窗口。只有 API Key 或接口暂未返回窗口时，挂件无法显示剩余比例。
- **需要单独检查安装条件**。在仓库根目录运行下方命令，仅执行环境预检，不注册插件。

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File .\gpt-longniang-observer\Install.ps1 -CheckOnly
```

</details>

## 开发与测试

主要入口为 [widget.ps1](gpt-longniang-observer/widget.ps1) 和 [widget.xaml](gpt-longniang-observer/widget.xaml)。[runtime](gpt-longniang-observer/runtime) 中的 `observer-core.mjs` 汇总会话，`observer-spend.mjs` 负责额度分摊，`observer-*.ps1` 负责贴边、动作与互动。新增素材后请同步更新 [安装清单](gpt-longniang-observer/runtime/install-files.json)。

在项目根目录打开 PowerShell。测试使用临时数据，无需注册插件。

```powershell
Set-Location .\gpt-longniang-observer
npm.cmd test
npm.cmd run test:windows
```

## 来源与许可

- 本项目由 [eloaor-git](https://github.com/eloaor-git) 维护，基于 [T7moris/GPT-Niang v1.3.6 Windows](https://github.com/T7moris/GPT-Niang/releases/tag/v1.3.6) 二次开发。感谢 **T7moris 与 GPT-Niang contributors** 提供桌面挂件、额度读取、插件注册和后台运行等基础功能。代码与一般文档沿用 [MIT License](LICENSE)，分发时请保留版权与许可声明。
- 详情窗、贴边和动效设计参考 [Antigravity Observer](https://github.com/yunjuanyunshu114-byte/antigravity-observer)。原版部分交互及 7 句语录来自 [MeteorNOX/DeepSeek-Balance-Whale-Widget](https://github.com/MeteorNOX/DeepSeek-Balance-Whale-Widget)，见[语录许可](gpt-longniang-observer/assets/quotes-LICENSE.txt)。
- **角色图片与派生图标不在代码 MIT 许可范围内**。原版素材仅按[原作者声明](gpt-longniang-observer/assets/CHARACTER-NOTICE.txt)随项目及非商业副本展示和分发，须保留声明及[来源说明](gpt-longniang-observer/assets/生成说明.md)。新增白龙装扮和演示图的来源与范围见[素材说明](docs/ASSETS.md)。
