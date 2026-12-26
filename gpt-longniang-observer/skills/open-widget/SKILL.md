---
name: open-widget
description: 在 Windows 上首次设置、打开或重新显示已安装的白龙观察窗。仅查询额度时直接使用 get_codex_usage。
---

在本机 Windows 上执行。先确认 Node.js 版本至少为 20，并确认 Codex 桌面主窗口已打开。

1. 从本技能文件所在目录向上两级定位插件根目录，将其中 `runtime/open-widget.ps1` 的绝对路径赋给 `$entry`。仅在用户选择设置或要求打开挂件时运行 `powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$entry" -Open`。无需执行 Install.ps1 或写入启动项。
2. 根据脚本输出确认挂件是否启动。若返回 ZIP 模式，使用原安装目录里的「打开白龙观察窗.cmd」。看不到主窗口时提示用户打开桌面应用后重试。排查时仅核对进程与窗口状态，避免输出会话、账号或配置内容。
3. 首次设置时提醒用户在 Codex 的钩子管理中审阅本插件的 SessionStart 钩子。信任后新会话可自动唤起，信任选择由用户操作。
