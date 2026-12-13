# Lychee

本地音乐播放器 · macOS 和 Windows · v1.0.8

[下载 Mac 本机编译包 Lychee.zip](https://github.com/hu-mini/lizhi/releases/download/v1.0.8/Lychee.zip) · [下载 Windows x64 单文件 Lychee.exe](https://github.com/hu-mini/lizhi/releases/download/v1.0.8/Lychee.exe) · [版本说明与校验值](https://github.com/hu-mini/lizhi/releases/tag/v1.0.8)

## 使用前准备

两个下载包都不含音频、个人收藏或播放记录。请准备匹配的本地音乐库，根目录下应有「01 专辑与单曲」「02 现场」「03 精选」「04 补充录音」四个文件夹。播放器使用固定索引，歌曲路径和文件名需要与索引一致。当前版本收录 545 首曲目，优先读取各专辑的 cover.jpg，另有 43 张内置备用封面。

## Mac

适用于 macOS 13 及以上，已在 Apple 芯片上测试。下载 Lychee.zip 到「下载」文件夹，解压得到 Lychee 文件夹。在确认来源可信后，打开终端执行以下命令。

```sh
make -C ~/Downloads/Lychee install
```

若系统提示安装 Apple 命令行工具，请完成安装后再次执行。也可使用 `xcode-select --install` 安装工具。首次编译完成会自动打开应用。以后直接打开 `~/Applications/Lychee.app`。遇到同名 App 时安装会停止，请先将旧版改名。应用在本机编译和签名，未经过 Apple 公证。

首次启动查找「文稿」中的 lizhi音乐库，以后自动打开上次选中的曲库。按 Command + O 可切换文件夹。曲库需要可写权限，播放时会在其中创建一个临时隐藏页面，正常退出时删除。

## Windows

将 Lychee.exe 放进曲库根目录，与上述四个目录并列，双击启动。首次运行自动准备本机缓存。找不到曲库时可点击「选择音乐库文件夹」。移动曲库后可按 Ctrl + O 重新选择。此版本为未签名的 Windows x64 可执行文件。

## 播放和升级

F7 上一首，F8 播放或暂停，F9 下一首。可在「显示」菜单切换全屏或置顶窗口。「曲库」支持搜索歌词、分类筛选、收藏和最近播放。「Aa」可调整字体、歌词大小、时间偏移和睡眠定时。需要跨版本迁移时，先在原版导出收藏和设置，再在新版导入。

1.0.8 修复了 Mac 切歌后播放失败、报错后按钮状态错误，以及切换曲库标签时面板自动关闭的问题。移除了 7 个独立的《青春》版本，保留两首串烧。旧曲目编号继续用于收藏和进度存储。

## 架构

```mermaid
flowchart TD
    A[Mac 本机编译包] --> B[AppKit 和 WKWebView]
    C[Windows 单文件 EXE] --> D[Go 启动器和版本缓存]
    D --> E[Electron]
    B --> F[共享播放器界面]
    E --> F
    F --> G[本地音频与封面]
    F --> H[曲目索引、同步歌词和备用封面]
    F --> I[本机偏好与播放记录]
```

- [main.m](main.m) 管理 Mac 窗口、曲库选择、系统媒体命令、偏好和导入导出。
- [main_windows.go](main_windows.go) 和 [unpack.go](unpack.go) 将 Windows 运行环境解压到 `%LOCALAPPDATA%\lizhi\Runtime` 下按摘要区分的缓存目录。
- [main.js](main.js) 和 [setup.html](setup.html) 管理 Windows 窗口、曲库定位和首次启动。
- [player.html](player.html) 是共享界面模板。[build.py](build.py) 从原始 552 首曲目的音乐库.html 读取 data 和 lyricData 数组，按原始编号筛选曲目，内嵌歌词与备用封面。发布包已经生成这些数据。

## 从仓库源码构建

需要 Python 3.9+ 和原始本地曲库。只需使用播放器时请下载上方发布包。仓库中的 player.html 尚未填入曲库数据。

在 Mac 上安装 Apple 命令行工具后执行以下命令。

```sh
python3 prepare_mac.py "/path/to/音乐库.html"
make -C Lychee install
```

构建 Windows 版还需 Go 1.24+、rsrc 和 [Electron 45.7.0 官方 Windows x64 ZIP](https://github.com/electron/electron/releases/download/v45.7.0/electron-v45.7.0-win32-x64.zip)。将 Go 的 bin 目录加入 PATH 后执行以下命令。

```sh
go install github.com/akavel/rsrc@v0.10.2
python3 build.py "/path/to/音乐库.html" "/path/to/electron-v45.7.0-win32-x64.zip" --output Lychee.exe
```

脚本校验 Electron 压缩包，运行 Go 解包测试并交叉编译 Windows x64 启动器。
