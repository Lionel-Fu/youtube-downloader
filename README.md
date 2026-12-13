# YouTube 视频下载器（Windows 一键版）

双击一个 `.bat` 文件，粘贴链接，选画质，完事。不用记命令行参数，不用自己配 ffmpeg。

这是一个套在 [yt-dlp](https://github.com/yt-dlp/yt-dlp) 外面的**中文交互封装**，本身不实现下载逻辑——真正干活的都是 yt-dlp 和 ffmpeg。

---

## 它做了什么

| | 裸用 yt-dlp | 用这个 |
|---|---|---|
| 装 ffmpeg | 自己下、自己配 PATH | 首次运行自动下到 `tools/`，不碰系统环境 |
| 选画质 | 记 `-S res:1080,vcodec:h264,ext:mp4:m4a` | 按 `1` |
| 合并音视频轨 | 记得加 `--ffmpeg-location` | 不用管 |
| 处理字幕 | 纠结 embed 还是 burn | 按 `1` / `2` / `3` |
| 更新 | 记得手动 `-U` | 菜单按 `6` |

---

## 快速开始

**1. 装 Node.js（可选，但建议装）**

新版 yt-dlp 用 Node 求解 YouTube 的 JS 签名挑战。不装也能用，但可能拿不到部分高码率格式。到 [nodejs.org](https://nodejs.org) 下 LTS 版，一路下一步即可。

**2. 双击 `下载YouTube视频.bat`**

第一次运行会问你要不要下载依赖（yt-dlp + ffmpeg，约 200 MB，只下这一次）。选 `Y`。

**3. 粘贴链接，回车**

也可以把链接直接拖到 `.bat` 文件上，跳过粘贴步骤。
（链接里带 `&` 时拖拽可能被截断，这种情况改成粘贴即可。）

文件默认保存到 `桌面\YouTube视频`。想换位置，在程序同目录建一个 `outdir.txt`，**里面只写一行完整路径**：

```
D:\我的视频\YouTube
```

也可以写 `%USERPROFILE%\Videos\YouTube` 这样的环境变量。**不需要预先建好文件夹**，第一次下载时会自动创建。不想用文件配置的话，命令行参数 `-OutDir "D:\某处"` 优先级更高。

---

## 画质选项

| 选项 | 说明 |
|---|---|
| `1`（默认） | 1080p MP4 / H.264，兼容性最好，手机电视都能放 |
| `2` | 最高画质，可能是 4K 或 AV1 编码，新设备才好放 |
| `3` | 720p 以内，省空间 |
| `4` | 只下音频，转成 MP3 |
| `5` | 带浏览器登录信息，用于会员视频或"确认你不是机器人" |
| `6` | 更新 yt-dlp |
| `7` | 更新 yt-dlp 和 ffmpeg |

---

## 字幕

下载时会问一句，三个选项：

- **内嵌字幕轨**（默认）——字幕作为独立轨道封进 MP4，**在播放器里可以开关**，不额外留文件。用的是 yt-dlp 的 `--embed-subs`。
- **单独存 .srt** ——生成一个同名 `.srt` 文件，方便自己改或做笔记。
- **不要字幕**

> 注意：内嵌 ≠ 烧录。字幕没有印死在画面上，你可以关掉。想烧进画面需要重新编码整段视频，速度慢且有画质损失，所以本工具没做这个选项。

字幕语言优先取 `zh-Hans` → `zh` → `en`。

---

## 代理

YouTube 在部分地区无法直连，需要你有自己的代理。程序会按这个顺序自己找：

| 顺序 | 来源 | 说明 |
|---|---|---|
| 1 | `proxy.txt` | 你手写的，优先级最高 |
| 2 | 环境变量 | `HTTPS_PROXY` / `HTTP_PROXY` / `ALL_PROXY` |
| 3 | Windows 系统代理 | 代理软件开了"系统代理"就能被读到 |
| 4 | 本地端口探测 | 依次试 `7897` `7890` `10809` `10808` `1080` `2080` |
| 5 | 直连 | 都不通就当不需要代理 |

运行时菜单里的「代理」那一行会显示最终用的是哪个。如果后面标了「自动检测」，说明不是你在 `proxy.txt` 里指定的——想固定下来就建一个：

```
http://127.0.0.1:7897
```

放在程序同目录，文件名叫 `proxy.txt`，**只写这一行**。也支持 `socks5://127.0.0.1:7891`。只有以 `http` 或 `socks` 开头的行会被读取，其他内容一律忽略。

- 换端口 → 改这一行
- 不需要代理 → 删掉 `proxy.txt` 或清空内容

首次下载依赖走的是同一套逻辑，会先把几条路线挨个测一遍（只发 HEAD 请求，很快），挑通的用。**如果全都不通，会明确告诉你去建 `proxy.txt` 并给出格式**，而不是只丢一句「无法连接到远程服务器」让人猜。

---

## 为什么不把 yt-dlp / ffmpeg 打包进仓库

三个原因：

1. **体积**：ffmpeg 静态构建单个 exe 约 165 MB，超过 GitHub 单文件 **100 MiB 硬上限**，直接 push 会被拒。
2. **许可证**：常见的 ffmpeg Windows 构建带 `--enable-gpl --enable-libx264`，是 GPL 构建。打包分发就要承担 GPL 的源码提供义务。
3. **更新**：YouTube 接口几个月就改一次。仓库里的二进制一个月后就过期，用户还得手动换。

所以仓库里只有脚本，首次运行时由 `fetch-tools.ps1` 从两个项目的官方 Release 下载最新版：

- yt-dlp：<https://github.com/yt-dlp/yt-dlp/releases/latest>
- ffmpeg：[BtbN/FFmpeg-Builds](https://github.com/BtbN/FFmpeg-Builds)（win64 GPL 构建）

`tools/` 目录已写进 `.gitignore`。

---

## 直接用 yt-dlp（进阶）

不想经过本工具，可以直接调底层：

```bat
tools\yt-dlp.exe --proxy http://127.0.0.1:7897 ^
  --ffmpeg-location tools\ffmpeg\bin ^
  -S "res:1080,vcodec:h264,ext:mp4:m4a" ^
  -P "%USERPROFILE%\Desktop\YouTube视频" ^
  "视频链接"
```

其他好用的参数：

- `-x --audio-format mp3` 只抽音频
- `--download-sections "*00:01:00-00:03:00"` 只下某个片段
- `-F` 先看有哪些格式再挑
- `--playlist-items 1-5` 下播放列表前 5 个

---

## 常见问题

**刷了一堆 `WARNING: Signature solving failed`**
不影响下载，可忽略。新版 yt-dlp 用 Node 做 YouTube 的签名挑战求解，部分请求会失败但会自动降级。

**提示 `Sign in to confirm you're not a bot`**
YouTube 判定为机器人。重新运行选 `5`，选你的浏览器，**先完全关掉浏览器**再跑，让脚本能读到登录 Cookie。

**下载到一半断了**
重跑同一条命令，yt-dlp 会断点续传。

**突然什么都下不了了**
大概率是 YouTube 改了接口。菜单按 `6` 更新 yt-dlp，通常就好了。建议一两个月主动更新一次。

**想要更高画质但下不到**
YouTube 部分高码率格式需要登录（会员 4K 也是）。用选项 `5` 带 Cookie。

**第一次运行就卡在下载依赖**
提示 `cannot reach GitHub, with or without a proxy` 时，说明自动探测的几条路都不通。建一个 `proxy.txt` 写上你的代理地址再跑，格式见上面「代理」一节。避免下载中途被打断，先确认代理稳定再开始——中断后重跑是从头下的。

---

## 目录结构

```
youtube-downloader/
├─ 下载YouTube视频.bat     ← 启动器，双击运行（纯 ASCII，约 17 行）
├─ app.ps1                 ← 主程序，所有中文界面和逻辑都在这里
├─ fetch-tools.ps1         ← 首次运行/更新时下载依赖
├─ proxy.ps1               ← 代理自动识别，被上面两个脚本共用
├─ proxy.txt.example       ← 代理配置模板
├─ outdir.txt              ← 可选，自定义保存位置（自己建，不入库）
├─ README.md
├─ LICENSE
└─ tools/                  ← 运行后生成，不入库
   ├─ yt-dlp.exe
   └─ ffmpeg/bin/{ffmpeg,ffprobe}.exe
```

## 为什么界面不在 .bat 里

cmd.exe 在 `chcp 65001`（UTF-8 代码页）下解析含中文的批处理文件时会发生**字节错位**，导致菜单行被当成命令执行，输出变成：

```
'��老设备放不了' is not recognized as an internal or external command
'MP3' is not recognized as an internal or external command
```

这不是偶发问题，而是可稳定复现的：中文字符越多、文件越长越容易触发。所以：

- `.bat` 只做一件事——用纯 ASCII 调起 `app.ps1`，自己不显示任何中文
- 中文界面、参数组装、错误提示全部在 `app.ps1` 里

**改代码时注意：** `app.ps1` 必须保存为 **UTF-8 带 BOM**（PowerShell 5.1 靠 BOM 判断编码，无 BOM 会按 GBK 解析导致乱码）。`.bat` 必须保持纯 ASCII。`.gitattributes` 已锁定 `*.bat` 用 CRLF 行尾。

## 命令行 / 自动化

`app.ps1` 支持直接传参，不弹菜单：

```
powershell -ExecutionPolicy Bypass -File app.ps1 -Url "视频链接" -Quality 1080 -Subs embed
```

| 参数 | 取值 |
|---|---|
| `-Quality` | `1080` / `best` / `720` / `audio` |
| `-Subs` | `embed` / `srt` / `none` |
| `-Browser` | `chrome` / `edge` / `firefox`（带 Cookie 下载） |
| `-OutDir` | 输出目录，默认 `桌面\YouTube视频` |
| `-Update` | 只更新 yt-dlp 后退出 |

可以用它写定时任务或批量脚本。

---

## 免责声明

本工具只是把 yt-dlp 包装成中文菜单，不提供、不托管、不代理任何视频内容。

- 仅用于下载你有权访问的内容，以及个人学习、存档、离线观看
- **版权归原作者所有**，二次上传、商用、搬运需要获得授权
- 请遵守你所在地区的法律法规和网站服务条款
- 使用本工具产生的一切后果由使用者自行承担

如果你是版权持有人并认为本工具不当，请开 issue 联系。

---

## License

本仓库自身的脚本以 [MIT](LICENSE) 授权。

下载的依赖各有其许可证：yt-dlp 为 Unlicense（公有领域），ffmpeg 构建通常为 GPL v3 —— 使用前请自行确认并遵守。

---

## English

A tiny Windows wrapper around `yt-dlp` for Chinese-speaking users. No bundled binaries — `fetch-tools.ps1` grabs the latest yt-dlp and ffmpeg from their official GitHub releases on first run.

```bat
下载YouTube视频.bat      :: double-click, paste a URL, pick a quality preset
```

Features: quality presets (1080p / best / 720p / MP3), subtitle embedding, browser-cookie login, proxy file support, one-key self-update.

Requires Windows 10+ and PowerShell 5.1. Node.js recommended (improves YouTube format availability).

Licensed under MIT. yt-dlp is Unlicense; ffmpeg builds are typically GPL — see above. This tool downloads content you are authorised to access; respect copyright and the terms of service of any site you use it with.
