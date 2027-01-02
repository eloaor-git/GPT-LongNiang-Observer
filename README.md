<div align="center">
  <img src="gpt-longniang-observer/assets/white-main.png" width="128" alt="银结白龙">
  <h1>白龙观察窗</h1>
  <p><strong>GPT-LongNiang-Observer</strong> · v1.9.1 · Windows 上的 Codex 桌面挂件</p>
  <p>戳一下看剩余额度，打开详情看对话用量。拖到窗口边缘，她会自己贴好。</p>
  <p>
    <a href="#交给-ai-安装"><strong>交给 AI 安装</strong></a>
    &nbsp; · &nbsp; <a href="#codex-插件市场">Codex 插件市场</a>
    &nbsp; · &nbsp; <a href="#zip-双击安装">ZIP 双击安装</a>
    &nbsp; · &nbsp; <a href="#动作与触发条件">动作与触发条件</a>
    &nbsp; · &nbsp; <a href="#低额度呆呆脸">低额度呆呆脸</a>
    &nbsp; · &nbsp; <a href="#连戳十下">连戳防御</a>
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

## 更新日志

- 2027-01-02 · v1.9.1　修复双屏拖动时角色在接缝回跳或被切掉的问题。窗口跟随模式可沿着跨屏的 Codex 窗口移动，桌面模式按松开鼠标时所在的屏幕落位。窗口外缘和桌面外缘仍可吸附。

## 安装

**两种安装方式选一种就够了。** 两者都能查看额度、打开用量观察窗、换装和互动。第一次显示默认是「银结白龙」，点一下她就能看额度，平时不用发指令。

| 选择 | 怎么启动 | 怎么管理 |
| --- | --- | --- |
| [Codex 插件市场](#codex-插件市场)（推荐） | 首次可以点插件的设置入口打开。信任会话启动钩子后，新建或恢复 Codex 会话时自动唤起 | 在 Codex 中更新、禁用或卸载。无需保留解压目录，不添加 Windows 登录启动项 |
| [ZIP 双击安装](#zip-双击安装) | 登录 Windows 后在后台等待，打开 Codex 主窗口就能显示，无需先开对话 | 保留解压目录，用里面的双击脚本打开、更新或停用 |

两种方式都需要 Windows 桌面、系统自带的 Windows PowerShell 5.1、[Node.js 20 或更高版本](https://nodejs.org/) 和已登录的 Codex 桌面应用。Codex 需支持插件市场和插件管理。使用 GitHub 市场源还需要 [Git](https://git-scm.com/downloads/win)。无需运行 `npm install`，也无需在挂件里填写 API Key。

### 交给 AI 安装

把下面这段发给能操作你电脑的 Codex 即可。

> 帮我安装并打开白龙观察窗 https://github.com/eloaor-git/GPT-LongNiang-Observer 。按 README 的 Codex 插件市场方式安装，先检查依赖和已有安装。确认插件已启用、挂件已显示，遇到需要我审核的钩子请提醒我。

### Codex 插件市场

1. 在 Codex 插件目录中添加本项目的**自定义市场源** `https://github.com/eloaor-git/GPT-LongNiang-Observer.git`。如果当前客户端没有添加市场的入口，可让 AI 按下方说明添加。
2. 切换到「白龙观察窗」市场，选择同名插件，点**安装**并启用。已由 AI 安装的用户可以直接进行下一步。
3. 在 Codex 的钩子管理中审阅本插件的 [SessionStart 钩子](gpt-longniang-observer/hooks/hooks.json)。信任后新建或恢复一次会话，保持 Codex 主窗口可见。若当前会话想立即显示，可点插件的首次设置入口，或选「打开白龙观察窗」。

[Codex 要求单独审核插件钩子](https://developers.openai.com/plugins/build/plugins)。这个钩子只负责在本机启动挂件。未信任时仍可手动打开或在聊天中查询额度。仅停在空白首页时，市场版可能尚未启动。

<details>
<summary>给安装助手和使用命令行的用户</summary>

先检查 Windows、Node.js、Git 和 Codex 插件管理功能。用 `codex plugin marketplace list --json` 检查已有来源。市场名为 `gpt-longniang-local`，插件 ID 为 `gpt-longniang-observer@gpt-longniang-local`。同一来源已经安装时复用它。发现 ZIP 版或同名的其他来源时，先按下文的切换说明处理，避免覆盖原安装。

首次从 GitHub 添加市场并安装时运行以下命令。每一步成功后再继续。

```powershell
codex plugin marketplace add https://github.com/eloaor-git/GPT-LongNiang-Observer.git --ref main --json
codex plugin add gpt-longniang-observer@gpt-longniang-local --json
codex plugin list --marketplace gpt-longniang-local --json
```

核对目标插件的 `installed` 和 `enabled` 均为 `true`。用户要求立即打开时，将第二步返回的 `installedPath` 保存为 `$installedPath`，运行下面两行。脚本会等到挂件显示并报告结果。

```powershell
$entry = Join-Path $installedPath 'runtime\open-widget.ps1'
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$entry" -Open
```

已经安装的用户也可用插件自带的 [打开挂件](gpt-longniang-observer/skills/open-widget/SKILL.md) 入口。钩子信任由用户在 Codex 中确认。

市场版无需运行 `Install.ps1`，无需手改 `config.toml` 或向插件缓存里写入本机路径。若客户端尚未刷新插件目录，重启 Codex 后再检查。

</details>

### ZIP 双击安装

1. [下载项目 ZIP](https://github.com/eloaor-git/GPT-LongNiang-Observer/archive/refs/heads/main.zip)，**完整解压**到一个准备长期保留、当前用户可写的独立文件夹。保留 `.agents` 与 `gpt-longniang-observer` 两个目录。
2. 双击根目录的 **`安装白龙观察窗.cmd`**。安装器会检查环境、生成本机配置、向 Codex 注册本地插件，并为当前用户设置登录启动。
3. 打开 Codex 主窗口。ZIP 版由 Windows 负责启动，无需额外启用会话钩子。

> 已经安装 GPT-Niang？请把本项目解压到另一个目录。两个版本使用独立的插件名、启动项和设置目录，可分别停用。若同时启动，两个挂件可能停在同一个角落，拖开即可。

## 怎么使用

| 想做什么 | 操作 |
| --- | --- |
| 看还剩多少额度 | 点一下角色。鼠标停在额度气泡上可延长显示时间。点气泡正文切到语录，再点收起 |
| 看哪段对话用得多 | 点气泡里的「详情」，或右键选择「用量观察窗」。在右上角切换最近的主会话，按 Esc 关闭 |
| 查看每日用量 | 切换 7、14 或 30 天，点击柱形查看当天的输入、输出、缓存和推理计数 |
| 换装和互动 | 右键「更换形象」选择装扮。气泡展开后继续戳，连戳有不同的动作和回应 |
| 定时换装 | 右键「随机换装与贴边」，选择 5、15、30 或 60 分钟。默认关闭，相邻两次会避开同一套 |
| 调整位置 | 拖近窗口边缘后松手。右键可关闭吸附和角色动效，或在「显示与位置」切换窗口跟随与桌面模式 |
| 重新打开 | 市场版选插件的「打开白龙观察窗」。ZIP 版双击 `打开白龙观察窗.cmd` |
| 在聊天里查询 | 选用「白龙观察窗」的 `get_codex_usage` 工具。ZIP 版也可以双击 `检测套餐.cmd` |

## 动作与触发条件

要体验全部动作，右键打开「更换形象」，选一套带编号的白龙装扮。**01～12 号装扮**都有专属表情、连戳和防御动作。「龙娘1」也有低额度呆呆脸。自己导入的图片保留原图，不会套上其他角色的脸。

| 形态 | 怎么触发 | 接下来会怎样 |
| --- | --- | --- |
| 待机 | 挂件可见，当前没有其他动作 | 轻轻呼吸。雾紫流苏会托腮、缓慢偏头 |
| 思考、吃点心、看书、喝茶 | 本机最近的主会话中，有一轮已开始、尚未结束，且最近一次活动距今不足 75 秒 | 按装扮随机抽取动作。持续思考时通常每 18～30 秒换一次，新一轮也会重抽。雾紫流苏的哈欠约 2 秒就收回 |
| 摸头 | 在角色身上单击并松开，别拖动 | 第一下先显示额度，摸头反应约持续 1.15 秒。气泡已收起时，下一次点击仍先看额度 |
| 护头、举星 | 连戳第 2 下护头，第 3 下举星 | 同时回应专属台词。可在「声音与点击」勾选「第三次戳戳收起气泡」，只改变气泡行为 |
| 预警、防御 | 连戳第 4 下亮起进度弧，第 5、8 下警告，第 10 下挡脸 | 探头回嘴后重新躲好。停止操作挂件 60 秒后放松，详见[连戳十下](#连戳十下) |
| 回答完成 | 右键开启「回答结束提醒」。收到本机回答完成事件，且挂件可以弹出提醒时触发 | 举星和各套装的完成表情交替出现。前台提醒约 8.5 秒，后台可临时置顶约 7 秒。拖动或打开菜单时会暂缓 |
| 低额度呆呆脸 | 任一有效额度窗口剩余 **≤ 10%** | 保持当前装扮，眼睛放空、嘴角挂着两滴口水。有效窗口都高于 10% 后恢复 |
| 音乐律动 | 右键开启「音乐律动」，播放音乐，等她听几拍 | 识别到节拍后跟着动。此时拖动可拿起，甩出后会碰边反弹。关闭律动后恢复普通交互 |
| 随机变色 | 点额度气泡正文、右键「换一句台词」或等自动语录弹出 | 默认每次抽取普通语录时，有 3% 的概率仅台词变色，0.5% 的概率整个挂件变色。防御台词使用固定的淡紫色气泡 |
| 贴边与回弹 | 开启「拖近边缘时吸附」，拖近边缘松手 | 靠近侧边会吸附到该侧，靠近角落可同时贴住两条边。想自由摆放就拖回中间 |

**同时触发时，先显示哪个？** 音乐律动开启时由律动控制动作。其余时间，表情按「防御 → 摸头或连戳 → 回答完成 → 低额度 → 思考 → 待机」的顺序显示。气泡和表情可以同时工作。例如，防御时仍能查看额度；额度偏低时戳她，摸头动作结束后又会发呆。

**想少动一点？** 右键「随机换装与贴边」关闭「角色动效」，保留表情切换，省去呼吸、回弹和贴边滑动。

**想让她自己说话？** 右键「自动语录」可选 1、5 或 15 分钟，挂件空闲时才会说话。普通语录约显示 5 秒，额度气泡约显示 9 秒。防御中暂停自动语录和定时换装，仍可手动换衣服。

### 低额度呆呆脸

<p align="center">
  <img src="docs/low-quota.png" width="86%" alt="银结白龙、初雪饺子和雾紫流苏在低额度时的空白眼、微张嘴和两滴口水">
</p>

v1.8.0 起，呆呆脸跟随用量观察窗的红色预警线，默认生效。比如 5 小时还剩 74%，每周只剩 10%，她也会发呆。只要有一个有效窗口仍在预警范围内，其他窗口恢复了也不会解除。

挂件只看最近 3 分钟内成功读取的账户额度，不用对话 Token 或分摊估算触发。已到重置时间的窗口会被跳过，刷新失败或读数过期时也不会沿用旧数据触发。想核对当前读数，可以右键「刷新额度」，再打开「用量观察窗」。

### 白龙衣橱

**12 号装扮 · 雾紫流苏**　宽松的淡紫色卫衣从一侧肩头滑落，银结流苏垂在耳边。她会托着腮慢慢呼吸，想事情时偶尔打个哈欠。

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

### 连戳十下

<p align="center">
  <img src="docs/defense.gif" width="288" alt="初雪饺子连戳后举星、拉起围巾挡脸、探头、缩回并放松的动作演示"><br>
  <sub>「初雪饺子」动作预览 · 隐藏了气泡，缩短了等待时间</sub>
</p>

对着角色连续点 10 下，**相邻两下间隔要小于 830 毫秒**。一次按下再松开算一下。停满 830 毫秒、拖动角色、右键或点击挂件上的其他控件，都会清空连击。

第 4 下，头顶的紫色弧线开始亮起。第 5 下她说「手，拿开。」第 8 下是「第八下。你选的。」第 10 下，她会用当前装扮的道具挡住脸，再偷偷探头回一句。

| 装扮 | 挡住 | 探头 |
| --- | --- | --- |
| 初雪饺子 | 等雪化了再摸。 | 这雪是绣的。 |
| 月泉祭司 | 隔着纱也看得见你。 | 真遗憾。 |
| 冬青铃铛 | 听见铃声了？ | 送客。 |
| 雾紫流苏 | 袖子里很安静。 | 因为你在外面。 |

探头回嘴约 **3.8 秒**后，她会重新缩回去。手动收起气泡会让她立即躲好。防御中再连戳十下也不会解除，换装后会改用新衣服的防御姿势。

从最后一次操作挂件起算，**满 60 秒**后，她会探头看看，再放下遮挡、轻轻弹回原位。点击、拖动或操作菜单会重新计时，鼠标掠过、自动刷新额度和在其他窗口打字都不会续时。

## 用量怎么算

- **订阅额度**来自本机 Codex 账户接口，包括可用窗口、已用比例和重置时间。其他设备使用同一账户时也会影响它。重置时间已到但还没读到新数据时，界面会显示待确认。
- **对话 Token** 来自本机主会话的计数事件。输入已包含缓存，输出已包含推理，不要重复相加。可以切换最近 10 个有计数的主会话。每日统计采用电脑本地日期，包含可读取的归档，跳过子代理。
- **会话额度消耗是分摊估算**。例如同一窗口的账户已用比例从 20% 升到 22%，这段时间某个对话占本机新增 Token 的四分之一，便给它分摊 0.5 个百分点。不同额度窗口分别计算。

模型、缓存、其他设备和日志缺失都会影响分摊结果。相邻读数间隔超过 15 分钟时重新建立基准。缺少可比较的读数时可能暂时没有估算值。请以账户接口为准，分摊值不等于官方逐会话账单。

## 本地数据与隐私

- 挂件通过本机 Codex `app-server` 读取套餐和额度。发起额度查询不会创建新对话。手动在聊天里调用工具时，当前会话会收到套餐、额度窗口和重置时间等查询结果。
- 观察窗读取 `CODEX_HOME`（默认 `%USERPROFILE%\.codex`）下的 `sessions`、`archived_sessions` 和 `session_index.jsonl`。统计模块在本机汇总计数，打开详情时读取会话标题。**分享截图前请检查会话标题**。
- `%LOCALAPPDATA%\GPTLongNiangObserver\state` 保存偏好、账户指纹、额度快照和带会话标识片段的用量汇总等。挂件不会把聊天记录或统计数据上传到本项目仓库。开启「音乐律动」时，在本机分析播放音频。
- [插件配置](gpt-longniang-observer/.mcp.json) 使用相对路径。含本机路径的 `installation.json` 由程序在本地生成，市场版存放在 `%LOCALAPPDATA%\GPTLongNiangObserver\plugin` 下，ZIP 版存放在解压后的插件目录内。反馈问题时请勿附上整个安装目录、状态目录、登录凭据或真实会话日志。

## 更新、停用与排查

**市场版**　在 Codex 中刷新市场源并更新插件。也可让安装助手依次运行 `codex plugin marketplace upgrade gpt-longniang-local --json` 和上面的 `codex plugin add` 命令，核对版本后新开会话。版本变化后若提示钩子已修改，请重新审核。要停用或卸载，在插件管理中选择对应操作即可。关闭所有 Codex 主窗口约 20 秒后，市场版也会退出。

**ZIP 版**　先双击 **`停用白龙观察窗.cmd`**，注销本项目的 Codex 插件、本地市场和登录启动项。要更新，将新版完整解压到原项目目录并重新安装。使用 Git 的用户可在停用后执行 `git pull --ff-only`，再运行安装脚本。

**切换安装方式**　两种方式共用插件 ID 和本机偏好。从 ZIP 版切换到市场版，先运行原目录的停用脚本。从市场版切到 ZIP 版，先卸载插件并移除本项目的市场源。等待原挂件退出后再安装。彻底清除数据前，请先备份 `%LOCALAPPDATA%\GPTLongNiangObserver` 里的自定义素材，再删除该目录。

<details>
<summary>安装失败、看不到挂件，或者额度没有显示？</summary>

- **添加市场时 GitHub 连接超时或重置**。若本机已配置 GitHub SSH，可把添加市场命令中的 HTTPS 地址换成 `git@github.com:eloaor-git/GPT-LongNiang-Observer.git`。也可以选用上面的 ZIP 方式。
- **找不到 Node.js**。安装后重新打开终端，运行 `node --version` 确认主版本至少为 20。
- **找不到兼容的 Codex**。打开已更新的 Codex 桌面应用后重试。可通过 `CODEX_CLI_PATH` 指向支持 `plugin marketplace add`、`plugin add` 和 `plugin list --marketplace` 的 `codex.exe`。
- **市场版看不到挂件**。将 Codex 主窗口切到前台，确认插件已启用。检查 SessionStart 钩子是否已信任，随后新开会话。若刚刚右键退出过挂件，可用「打开白龙观察窗」恢复。
- **ZIP 版看不到挂件**。先打开 Codex 主窗口，双击 `打开白龙观察窗.cmd`。计划任务注册被拒绝时，安装器会尝试使用当前用户启动文件夹中的快捷方式。
- **额度为空**。确认已使用 ChatGPT 账号登录 Codex，且当前套餐提供订阅额度窗口。只有 API Key 或接口暂未返回窗口时，挂件无法显示剩余比例。
- **检查 ZIP 版安装条件**。在仓库根目录运行下方命令，仅执行环境预检，不注册插件。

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
