# 角色与图片来源

| 文件 | 来源与用途 |
| --- | --- |
| `gpt-longniang-observer/assets/gpt-dragon-niang-bust.png` | 上游 GPT-Niang v1.3.6 随附的半身角色，保留为可选形象和载入失败时的后备形象 |
| `gpt-longniang-observer/assets/white-*.png` | 本分支根据角色参考、使用图像生成工具制作的白龙装扮、动作和表情图集。普通表情的裁切坐标见 `white-layouts.json`，姿势间的尺寸和底边校准值见 `white-alignment.json` |
| `gpt-longniang-observer/assets/white-*-cover.png` | 前 11 套沿用机器学习交互课件 C11 的人形防御图集，由 WebP 无损转为 PNG。第 12 套使用为「雾紫流苏」绘制的袖口防御动作。每套均为 800 × 400 的透明图集，右半张挡住，左半张探头 |
| `gpt-longniang-observer/assets/white-tassel*.png`、`docs/tassel.png` | 「雾紫流苏」由 ImageGen 根据服装参考和原有挂件画风生成，按动作拆分为立绘、表情和动作素材。预览图使用挂件的 WPF 控件离屏渲染 |
| `gpt-longniang-observer/assets/low-quota-*.png`、`docs/low-quota.png` | ImageGen 根据表情参考和现有立绘生成 13 个内置形象的低额度表情。裁切坐标和对齐参数保存在 `low-quota.json`，预览图由挂件的 WPF 控件使用模拟读数渲染 |
| `docs/defense.gif` | 使用挂件自身的 WPF 窗口和「初雪饺子」素材离屏录制。为集中展示动作，隐藏气泡并缩短停顿与防御等待时间 |
| `docs/bubble.png`、`docs/observer.png` | 观察窗界面示例。用量数字由演示数据生成，界面细节可能随版本变化 |

上游角色的[素材声明](../gpt-longniang-observer/assets/CHARACTER-NOTICE.txt)与[生成说明](../gpt-longniang-observer/assets/生成说明.md)随项目保留。原版角色、派生图标及图片副本仅在声明允许的范围内随项目及其非商业副本使用，禁止未经授权拆分为独立素材包或用于商业用途。

新增装扮和演示图作为本项目挂件与说明的一部分提供，不包含在代码的 MIT 许可中。引用的角色、设计及商标权利归各自权利人。需要单独分发、商用或改作其他用途时，请取得相关权利人的授权或自行替换素材。

语录另见 [quotes-LICENSE.txt](../gpt-longniang-observer/assets/quotes-LICENSE.txt)。按下和松开的两个 WAV 反馈音沿用上游 Windows 版随附文件。
