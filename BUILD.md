# 打开、运行与导出

## 直接游玩

无需 Godot。到 Releases 下载完整 Windows ZIP，全部解压后运行 `EndfieldMonopoly-M2/EndfieldMonopoly.exe`，保留同目录 PCK。PCK 已包含运行素材；以下编辑器步骤仅适用于修改源码。

## 环境

- Godot 4.7.2；工程配置采用 GL Compatibility 渲染器。
- 工程入口：`game/project.godot`。
- 主场景：`res://map_f_playable.tscn`。
- 资源：按根目录 `ASSET-REQUIREMENTS.json` 自行准备有权使用的素材，并保持相对路径。

## 运行

在 Godot 中导入工程，等待资源导入完成，再运行主场景。源码归档不含资源，缺少素材时会出现加载错误；仓库未提供替代资源或一键补全工具。

需要静音调试时，使用以下命令，并仅在该测试进程中将 Master 总线静音：

```powershell
godot --path game --audio-driver Dummy
```

`godot` 代表本机 Godot 可执行文件路径。不要改动系统音量、真实存档的声音设置或既有游戏窗口。

## Windows 导出

准备合法素材与相同版本的官方导出模板，在 Godot 编辑器中配置 Windows Desktop 导出预设，按需导出 EXE/PCK。仓库不包含本机导出模板或保证可直接使用的本机导出环境。

## 完整性

`SOURCE-MANIFEST.json` 保存游戏源码文件的大小与 SHA-256，可用于核对所列源码。GitHub 发布附件另附 `SHA256SUMS.txt`，用于核对整个源码 ZIP；两者覆盖范围不同。
