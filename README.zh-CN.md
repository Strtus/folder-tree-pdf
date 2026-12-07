# Folder Tree PDF

[English](README.md) · 简体中文

在 Windows 文件资源管理器中，右键即可将文件夹结构导出为简洁的等宽字体 PDF。支持选择展开一层、两层或全部可见层级，并可为目录附加行内备注；仅使用 Windows 内置组件，无需第三方依赖。

![Windows 右键菜单中的「导出文件树为 PDF」子菜单，包含展开一层、两层和全部选项](docs/images/01-context-menu.png)

## 安装

需要 Windows PowerShell 5.1、支持 VBScript 的 Windows Script Host，以及 Microsoft Print to PDF。

在仓库根目录打开 PowerShell 并运行以下命令。安装仅对当前 Windows 账户生效，无需管理员权限：脚本会复制到 `%LOCALAPPDATA%\FolderTreePdf`，并在当前用户注册表中添加文件夹右键菜单。

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Install.ps1
```

## 导出文件树

1. 在文件资源管理器中右键单击目标文件夹（Windows 11 需先点击「显示更多选项」打开经典右键菜单）。
2. 打开「导出文件树为 PDF」，选择展开层级：
   - **展开一层**：仅显示当前目录的直接内容。
   - **展开两层**：进一步展示各子目录的直接内容。
   - **展开全部**：递归展开全部可见目录与文件。
3. 导出会在后台静默完成，PDF 保存在所选文件夹的同级目录中（例如 `RVDLAB-文件树-两层.pdf`）。重复导出时会自动追加 `(2)`、`(3)` 等编号，不会覆盖已有文件。

导出结果按目录优先、名称排序，跳过隐藏项目；目录链接（符号链接与联接点）仅作为末端条目列出，不会递归展开。过长的路径或备注会沿树形缩进换行，并自动分页。

### 三档效果对照

以下示例均基于 [RVDLAB](https://github.com/Strtus/rvd-railbench) 中的同一组公开目录结构导出：

| 展开层级 | 行数 | 有备注 | 无备注 |
| --- | ---: | --- | --- |
| 展开一层 | 9 | [查看](docs/images/02-depth-one.png) | [查看](docs/images/05-depth-one-no-notes.png) |
| 展开两层 | 23 | [查看](docs/images/03-depth-two.png) | [查看](docs/images/06-depth-two-no-notes.png) |
| 展开全部 | 50 | [查看](docs/images/04-depth-all.png) | [查看](docs/images/07-depth-all-no-notes.png) |

![展开两层并附有行内目录备注的 RVDLAB 文件树](docs/images/03-depth-two.png)

## 添加目录备注

在需要说明的目录（包括根目录）中创建 UTF-8 编码的 `.folder-note.txt`，在第一行写一句简短说明。导出时，该说明会显示在目录名后方：

```text
├── configs/  # 导轨和仿真配置
```

- `.folder-note.txt` 本身不会出现在导出的文件树中。
- 若目录内没有可用的 `.folder-note.txt`，工具会回退读取 `desktop.ini` 中的纯文本 `InfoTip`。
- 读取备注时会跳过云端占位文件和目录链接，不会触发云盘按需下载；备注文件不可读时也不会中断导出。
- AI Agent 创建目录时也可按同样约定写入 `.folder-note.txt`，让导出的目录树自带说明。

## 命令行导出

在仓库根目录直接运行导出脚本，即可自定义输出路径或接入自动化流程：

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\src\Export-FolderTreePdf.ps1 -Folder .\src -OutputPdf .\src-tree.pdf -Depth 2
```

- `-Folder`：要导出的目标目录路径。
- `-OutputPdf`：新的 `.pdf` 输出路径，所在父目录须已存在（不会覆盖已有文件）。
- `-Depth`：可选，非负整数，限制展开层数；省略则展开全部层级。

## 卸载

移除当前用户的右键菜单项，并清理 `%LOCALAPPDATA%\FolderTreePdf` 中已安装的脚本：

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Uninstall.ps1
```
