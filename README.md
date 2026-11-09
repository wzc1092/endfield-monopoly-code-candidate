# 终末地大富翁

以《明日方舟：终末地》世界观与双城环境为参考、以《大富翁11》为玩法蓝本的非官方同人桌游 Demo。围绕买地、建设、卡牌、神明与 2v2 组队展开。

**当前源码版本：0.4.1 · RC-20261101-M2**

**发布标签：v0.4.1-m2 · 预览版**

**母版：IU28-20261028-R4**

## 视频演示

[▶ Bilibili：终末地大富翁｜买地建设、卡牌、神明与2v2组队](https://www.bilibili.com/video/BV1LmWJ6LEjg/)

作者：Niao仙人。视频用于展示项目概念与玩法，不作为当前 M2 构建逐项验收的依据。

## 项目内容

- 双城棋盘环境：武陵与四号谷地。
- 地产购买、建设、升级与费用结算。
- 卡牌获取、使用及相关事件。
- 神明效果与 2v2 组队机制。
- 本地存档恢复、结算与重新开局。

## 直接下载游玩（Windows）

**[下载完整 Windows 试玩包](https://github.com/wzc1092/endfield-monopoly-code-candidate/releases/download/v0.4.1-m2/EndfieldMonopoly-0.4.1-RC20261101-M2-Windows-local.zip)**（约 639 MB，ZIP 压缩包）。

1. 下载后完整解压。
2. 进入 `EndfieldMonopoly-M2` 文件夹，运行 `EndfieldMonopoly.exe` 或 `StartGame.cmd`。
3. 保留同目录的 `EndfieldMonopoly.pck`；它包含游戏运行所需的模型、贴图、界面、声音等资源。

这是解压即玩的便携试玩包，不需要安装 Godot，也不需要自行寻找运行素材。无需安装向导，不能单独拿走 EXE。

从标题进入开始对局，选择配置和四名角色；人类回合可先用牌，再用 GO 推进移动，按地点提示处理地产、卡牌或服务。结算后可返回准备并重开。

## 源码与版本

到 [Releases](https://github.com/wzc1092/endfield-monopoly-code-candidate/releases) 下载本版源码归档及校验文件；更新内容见 [CHANGELOG.md](CHANGELOG.md)。

本仓库的 Git 源码与源码 ZIP 包含项目配置、脚本、着色器、运行数据及必要根场景；源码部分不含素材。**完整 Windows 试玩包另附在 Releases，已经包含运行素材。** 资源路径清单见 [ASSET-REQUIREMENTS.json](ASSET-REQUIREMENTS.json)。

## 修改源码／打开工程

1. 安装 Godot 4.7.2。
2. 在你拥有相应使用权限的本地环境中，准备资源清单要求的素材，放入 `game/assets/`，保持原有相对路径。
3. 用 Godot 打开 `game/project.godot`，等待导入。
4. 运行主场景 `game/map_f_playable.tscn`。

**仅运行 Git 源码需要自备素材；直接游玩请下载上方完整 Windows 包。** 导出要求与静音测试说明见 [BUILD.md](BUILD.md)。

## 当前状态

M2 修复了只更新部分显示设置时访问缺失字段的问题：保留已有完整设置，再合并已校验的变更。

已有本地回执记录设置 24 项、页面 204 项，以及同包 30 日程序对局／存档恢复／结算／重开 108 项检查通过。这些是原完整本地候选的程序检查结果，不代表不含素材的仓库可独立运行，也不替代真人、实体手柄、跨机性能和最终审美验收。自然整局覆盖仍为部分覆盖。

具体限制见 [KNOWN_ISSUES.md](KNOWN_ISSUES.md)，素材与权利说明见 [THIRD_PARTY.md](THIRD_PARTY.md)。

## 反馈

请通过本仓库 Issues 提交问题，附版本号、复现步骤、预期与实际结果；截图或日志请先移除个人信息与凭证。素材缺失请先对照资源清单。

本项目为非官方同人研究与试玩项目，与相关原作权利方无隶属或官方合作关系。本仓库未指定开源许可证，不授予第三方素材或原作内容的再分发许可。
