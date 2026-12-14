# 为统信 UOS Desktop 20 专业版 amd64 构建 SyncClipboard 3.3.5

## 在 GitHub 云端生成安装包

1. 将仓库根目录的 `.github/workflows/build-uos20.yml` 和整个 `packaging/uos20/` 提交到你的 GitHub 仓库默认分支。也可复制这两部分到一个独立的打包仓库。Fork 首次使用时，在 Actions 页按提示启用工作流。
2. 打开 **Actions → Build SyncClipboard 3.3.5 for UOS 20 → Run workflow**，选择默认分支，再点击绿色按钮。
3. 打开成功的运行，在 **Artifacts** 下载 `SyncClipboard-3.3.5-UOS20-amd64` 并解压。解压目录包含 deb、`SHA256SUMS` 和 `verification.txt`。
4. 在解压目录运行以下命令。安装和卸载需要目标电脑的管理员权限。云端编译无需你的电脑或 sudo 密码。

```bash
sha256sum -c SHA256SUMS
sudo apt install ./SyncClipboard-3.3.5-UOS20-amd64.deb
```

可在应用启动器搜索 **SyncClipboard**，也可从桌面会话的终端运行 `syncclipboard`。以普通用户启动应用。

```bash
sudo apt remove syncclipboard
```

卸载会保留用户配置。如果已安装官方包且 APT 因版本关系跳过安装，可先卸载旧包，再安装本包。

## 构建来源和兼容性

- 官方 `v3.3.5` 标签对应 `dc6102769d2298ed63750e2a959a96c95400b72b`。工作流固定该提交并递归检出子模块。当前提交没有子模块。
- 依据官方编译工作流，使用 .NET SDK 10.0.302，从 Avalonia 桌面项目发布 `net10.0`、`linux-x64`、Release、自包含版本。
- 包版本为 `3.3.5-2+uos20`，使用 xz 压缩控制档和数据档。保留上游应用入口、图标和许可证。补丁跳过面向内置更新的 NativeAOT 辅助程序，避免引入来自编译环境的新版系统库。开机启动项使用应用内嵌 desktop 文件并可正常关闭。应用后续通过手动安装新的 deb 更新。
- 云端检查实际安装包和 ELF 所需的 GLIBC、GLIBCXX、CXXABI 版本，并在带 glibc 2.28 的 Debian 10 amd64 容器里用 APT 安装和运行 Xvfb 冒烟测试。Debian 容器共用托管 runner 内核，UOS 20、4.19 内核和 DDE 的结果需在真机确认。运行摘要和报告列出结果。

## UOS 20 真机测试

1. 用 `dpkg --version`、`getconf GNU_LIBC_VERSION` 和 `uname -m` 记录环境。安装后检查 `dpkg-query -W syncclipboard`，从启动器打开应用。若失败，从终端运行 `syncclipboard` 收集错误日志。
2. 检查 DDE 托盘图标是否显示。关闭主窗口后，从托盘菜单重新打开设置和历史记录。
3. 在文本编辑器复制 `统信 UOS 剪贴板测试 123`，查看本地历史再粘贴，确认中文完整。登录同一同步账号，在 UOS 和另一设备分别发送一次，验证双向内容。
4. 从截图工具复制一张小图到剪贴板，检查历史中的预览，并粘贴到图片编辑器。再在另一设备接收图片并粘贴，确认图像完整。

UOS 包面向 DDE 的 X11 会话。SharpHook 8.0.0 上游固定的 libuiohook 提交为 `a41658fb2bef7503a3bcb305ab8bf849755fe906`，本包在 Debian 10 中重编加载器和 XRecord 后端。全局快捷键使用默认的 XRecord 模式。低级 X11 和 Wayland 后端未打包。打包目录中的兼容头文件为旧版 xkbcommon 补齐 Unicode 到键符的转换。

SQLite 3.53.3 与 Magick.Native 也使用匹配的上游源码在 glibc 2.28 上重编。ImageMagick 链接 Debian 10 提供的格式依赖，包括 PNG、JPEG、TIFF 和 WebP。可用格式与官方包可能有差异，例如 JPEG XL。包内移除了可选的 .NET LTTng 跟踪组件。
