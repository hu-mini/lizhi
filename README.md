# Lychee

[下载 Mac 版（Apple 芯片）](https://github.com/hu-mini/lizhi/releases/download/v1.0.2/Lychee.zip) · [下载 Windows x64 单文件版](https://github.com/hu-mini/lizhi/releases/download/v1.0.2/Lychee.exe) · [版本说明与校验值](https://github.com/hu-mini/lizhi/releases)

**Mac**（M 系列芯片，macOS 13 及以上）解压 `Lychee.zip`，将 `Lychee.app` 拖入「应用程序」。应用采用本地签名，未经 Apple 公证，macOS 可能阻止首次打开。

**v1.0.2 播放快捷键**　F7 上一首，F8 播放或暂停，F9 下一首。若系统把这排按键用于其他功能，请在播放器前台按住 Fn 再试。

Mac 版默认查找「文稿 → lizhi音乐库」。移动应用后仍可读取原曲库。如果移动了曲库，请在「曲库 → 选择音乐文件夹」中重新关联包含以下四个分类的目录。

**Windows x64** 把 `Lychee.exe` 放进已有音乐库，与 `01 专辑与单曲`、`02 现场`、`03 精选`、`04 补充录音` 四个目录并列，双击启动。首次运行会在本机缓存播放器。找不到曲库时，可在弹窗里选择根目录。

播放器使用预先生成的曲目索引和歌词，音频和专辑封面从本地读取。文件名和目录结构需与索引一致。点击「曲库」可按歌词搜索，点击歌词可跳转播放，「Aa」提供字号、字体、时间校准和睡眠定时。

## 播放器架构

Mac 版直接启动应用包中的 Electron。Windows 单文件版由 Go 启动器准备运行环境。两个版本共用播放器界面。

```mermaid
flowchart TD
    Mac["Lychee.app · macOS"] --> E
    A["Lychee.exe · Go 启动器"] --> B{"已缓存该版本？"}
    B -->|首次运行| C["解压内嵌 runtime.zip 到临时目录"]
    C --> D["重命名为版本缓存目录"]
    D --> E["Electron 主进程"]
    B -->|已缓存| E
    A -->|LIZHI_LIBRARY_DIR| E
    E --> F["定位并验证音乐库目录"]
    F -->|本地文件 URL| G["player.html · 播放界面"]
    H["内嵌曲目索引和歌词"] --> G
    I["本地音频与 cover.jpg"] --> G
    G --> J["HTML Audio 播放时钟"]
    J --> K["高亮歌词与滚动定位"]
    G <-->|收藏、历史、进度和偏好| L["localStorage"]
```

| 文件 | 职责 |
| --- | --- |
| [main_windows.go](main_windows.go) | 从外层 EXE 的位置取得曲库路径，启动缓存中的播放器 |
| [unpack.go](unpack.go) | 用运行包的 SHA-256 前 10 字节区分缓存版本，检查解压路径并处理并发启动 |
| [main.js](main.js) | 优先检查外层 EXE 所在目录，再检查上次选择的目录等位置。管理窗口、菜单和文件夹选择 |
| [player.html](player.html) | 负责播放、曲库搜索、歌词校准、逐行同步和设置导入导出 |
| [build.py](build.py) | 从现有曲库 HTML 读取数据，打包 Electron 运行时，测试并编译 Windows x64 启动器 |
| [unpack_test.go](unpack_test.go) | 检查含中文和空格的路径、首次解压和二次缓存复用 |

运行组件位于 `%LOCALAPPDATA%\lizhi\Runtime\player-<版本摘要>`。每次启动检查缓存中的 EXE 是否存在。歌词按曲目序号与索引对应，时间单位为秒。内嵌数据在构建时确定，新增歌曲需更新索引并重新构建。

## 从源码构建 Windows 版

请使用 main 分支源码。v1.0.0 标签早于源码提交。需要 Python 3.9+、Go 1.24+、[Electron 45.7.0 Windows x64 ZIP](https://github.com/electron/electron/releases/download/v45.7.0/electron-v45.7.0-win32-x64.zip)，以及带有曲目和歌词数据的本地 `音乐库.html` 和对应音频。

在源码目录执行，按实际位置替换路径。

```sh
python3 build.py "/path/to/音乐库.html" "/path/to/electron-v45.7.0-win32-x64.zip" --output Lychee.exe
```

Windows 可将 `python3` 换成 `py -3`。脚本校验 Electron 压缩包，在临时目录生成运行包并执行 Go 测试，随后交叉编译。可选参数 `--png icon.png` 指定窗口图标，`--ico icon.ico` 指定外层 EXE 图标，后者需要将 `go install github.com/akavel/rsrc@v0.10.2` 安装的 rsrc 加入 PATH。

### 曲库输入格式

`音乐库.html` 需包含以下两行格式的 JSON 声明，每个数组独占一行。下面的示例使用虚构数据。

```js
const data=[["01 专辑与单曲","示例专辑","示例曲目","示例歌手",1,1,180,320,"有","01 专辑与单曲/示例专辑/示例曲目.mp3"]];
const lyricData=[[[0,"第一句"],[5.5,"第二句"]]];
```

曲目字段依次为分类、专辑、歌名、歌手、碟号、曲号、时长秒数、码率、歌词标记和相对路径。歌词条目可以是时间与文本对的数组、纯文本行数组，或表示缺失的 `null`。构建过程会把索引与歌词嵌入程序，公开发布前请检查输入内容。

源码版使用官方 Electron 运行时，内层可执行文件的图标及版本信息可能与首次发布包不同。已在 macOS 上完成交叉编译和解压测试，Windows 真机运行尚待验证。
