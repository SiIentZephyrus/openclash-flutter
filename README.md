# OpenClash Mobile

一个基于 Flutter 的 OpenClash / Mihomo 安卓远程控制客户端。借鉴 [MetaCubeXD](https://github.com/MetaCubeX/metacubexd) 的卡片、策略组和延迟标识，使用适合手机操作的底部导航。

## 功能

- 概览：实时上传/下载速率、流量曲线、累计流量、连接数、内存和当前代理。
- 代理：按配置顺序显示策略组和节点延迟、可折叠策略组、节点选择、固定顶部的全部/策略组/节点分范围搜索、延迟/名称排序、规则/全局/直连模式。支持卡片、列表、紧凑三种布局并保存布局偏好。固定工具栏和悬浮菜单支持全部收起、全部展开、返回顶部和刷新。
- 测速：节点按钮只测试本节点，不切换节点；策略组按钮测试该组及其成员；悬浮菜单支持测试所有节点或所有策略组当前路线。批量请求去重，最多 6 个并发，显示进度、超时与失败。策略组未单独测速时沿当前选中路线读取节点延迟，不把未测速当成 0 ms。
- 策略组流量：在策略组标题下显示实时上传、下载速率，折叠后仍可查看，三种布局均支持。复用每秒推送的连接快照，按实际代理链归属统计，以相邻快照的字节增量和实际时间间隔计算速率；嵌套策略组各自显示经过本组的流量，不能将各组速率简单相加。首次采样、连接断开或超过 4 秒没有数据时显示「—」，收到连续快照后恢复；无活跃流量时显示 0 B/s。快照之间已结束的短连接可能未计入。
- 策略组跳转：组类型节点的测速按钮旁提供独立跳转按钮，点击后直接滚动至该组标题、展开全部节点并短暂高亮。已选中的组节点再次点击卡片，也会直接跳转；未选中的组节点点击卡片仍执行选择。跳转会清除搜索条件，保留其他组的展开状态，不改变节点选择或代理模式；原本隐藏的组也可通过此入口查看。按实际标题位置校正滚动，兼容长列表、键盘收起和末尾较短的策略组，卡片、列表、紧凑布局均支持。
- 订阅节点：合并 `/proxies` 与 `/providers/proxies` 数据，显示订阅节点的真实协议类型和延迟，按所属集合进行测速。旧内核缺少集合内单节点测速接口时，批量测速会按集合执行一次健康检查，再读取结果；单节点按钮会明确提示内核限制，不偷偷测试整个集合。
- 从代理快捷菜单或连接页的路由规则标签打开订阅与规则集管理。可查看节点或规则数量、内核提供的更新时间，也可手动更新集合并查看结果。
- 连接：搜索活跃连接、查看来源与代理链、关闭单条连接，以及搜索路由规则。后台持续保留已结束连接 5 分钟，搜索覆盖活跃及近期已结束连接，并持续加入最新记录；已结束连接单独标记且不能再次关闭。清空搜索后只显示活跃连接。支持手动暂停显示、刷新快照与继续；历史仅保存在内存中，断开或更换控制器时清空。
- 日志：WebSocket 实时推送、级别筛选、文本搜索、暂停显示、跟随最新、复制和清空。搜索时自动固定日志快照并停止跟随，可手动刷新快照或继续实时筛选；清空搜索后恢复自动刷新，手动暂停则保持暂停。后台持续接收，最多保留 1,500 条。
- 打开连接详情可查看完整地址、持续时间、具体匹配规则及代理链。支持按来源设备和策略组筛选，并可在确认后关闭当前控制器的全部活跃连接。
- 首次启动须配置控制器。地址和 API Secret 加密保存在本机，可保存多个控制器并切换。连接诊断显示控制接口状态、中断的实时通道和本次启动最近连接成功时间，支持手动重连。
- 在测速设置中可自定义默认测速地址和单节点超时。测速优先使用订阅集合配置的地址，支持取消批量测速以及重试失败和超时节点。代理快捷入口支持收藏策略组。
- 界面跟随系统深色模式。Android 可将当前筛选后的日志保存为 UTF-8 文本文件或分享到其他应用。
- 操作提示：统一为带状态图标的顶部浮层卡片，测速结果分列成功、超时、失败统计；支持手动关闭、滑动收起和自动消失，新提示直接替换旧提示。表单错误和测速进度使用相同视觉风格。

这是远程控制面板，不在手机上运行代理内核，也不会创建 Android VPN。

## 安卓安装和连接

最新安装包从 [GitHub Releases](https://github.com/SiIentZephyrus/openclash-flutter/releases) 下载，本地构建输出到 `dist/`。按 CPU 架构分别提供 `OpenClash-1.1.1-arm64-v8a.apk`（64 位 ARM）、`OpenClash-1.1.1-armeabi-v7a.apk`（32 位 ARM）和 `OpenClash-1.1.1-x86_64.apk`（64 位 x86）。只需安装与设备匹配的一个 APK，无需同时安装。分包减少单个安装包中不需要的原生库。

无本地配置时只显示控制器配置页，不能进入面板；App 不包含演示数据。

1. 将 APK 传到安卓设备并安装，手机与路由器连接同一局域网。
2. 在 OpenClash 中确认外部控制器端口和 Secret，确保控制器允许局域网访问。
3. 首次启动时填写 `http://192.168.1.1:9090`（替换成实际地址和端口）及密钥，点击「保存并进入」。这里不是 LuCI 管理页面的地址。

地址和 Secret 作为一份配置保存在系统安全存储中（Android 使用加密存储），不会把密钥写入普通偏好设置。下次启动自动沿用配置；路由器暂时不可达时保留配置并自动重试。手动修改的地址或密钥验证失败、或保存失败时，仍保留原配置。旧版本只有地址没有密钥，因此升级后会预填旧地址，需要重新连接保存一次。

HTTP 和 WebSocket 访问基于 [Mihomo 官方 API](https://wiki.metacubex.one/api/)。HTTPS 控制器使用 WSS，保留证书验证。

已保存的控制器和各实时通道独立重试，等待时间从 4 秒逐步增加到最多 60 秒。Android 7.0 及以上设备收到默认网络可用通知时，会立即重试正在等待的连接。流量、内存和连接通道连续 12 秒未收到有效数据时会触发重连。日志通道允许长时间没有新消息。

Android 已配置 INTERNET 权限和明文网络访问，以支持局域网常见的 HTTP 控制器。

## 开发和打包

使用 Flutter 3.38.4 / Dart 3.10.3 验证，需要 Android SDK 和 JDK 17 或更高版本。

```sh
flutter pub get
flutter run
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

Windows 可直接运行打包脚本，默认按 CPU 架构分包，并将文件按版本重命名输出到 `dist/`，同时生成 SHA-256 校验文件：

```powershell
.\scripts\build-android.ps1
```

Flutter 原始分包输出位于 `build/app/outputs/flutter-apk/app-<ABI>-release.apk`。如确实需要包含所有架构的通用包，可运行 `flutter build apk --release`。

本地未配置签名时使用本机 Android debug 证书。可在 `android/key.properties` 配置 `storeFile`（绝对路径）、`storePassword`、`keyAlias`、`keyPassword`，release 构建会优先使用这份配置。签名文件和密钥均被 Git 忽略。默认包名为 `dev.silentz.openclash_client`；后续版本应沿用相同证书，才能覆盖安装并保留本地设置。

## GitHub Actions 构建与发布

[Android APK 工作流](https://github.com/SiIentZephyrus/openclash-flutter/actions/workflows/android.yml) 使用固定 Flutter 3.38.4 和 JDK 17，先运行静态分析及测试，再构建 ARM64、ARMv7、x86_64 三个 APK，附带 SHA-256 校验文件。

- 推送 `main`：自动检查、构建，并将三个 APK 和 SHA-256 校验文件发布到 `v版本号` 对应的 [GitHub Release](https://github.com/SiIentZephyrus/openclash-flutter/releases)。安装包也在 Actions 的 Artifacts 中保存 14 天。
- 向 `main` 提交 PR：只检查、构建和保存 Artifacts，不发布 Release。
- 手动发布：进入 Actions → Android APK → Run workflow，选择 `main`，保留 `publish=true`。需要预发布版本时勾选 `prerelease`。
- 标签发布：将 `pubspec.yaml` 更新为新的 `版本号+构建号` 后，推送对应的 `v版本号` 标签，例如 `version: 1.0.6+7` 对应 `v1.0.6`，自动构建并发布。

发布版本与文件名取自 `pubspec.yaml`，标签必须匹配。已发布的版本不会被覆盖；同版本再次构建会保留原 Release，更新 App 时需递增版本号和构建号。发布先创建草稿，全部安装包上传成功后才对外显示，再检查四个下载附件是否存在；同一提交上传失败留下的草稿可以重新运行继续上传。构建、发布均无需个人访问令牌，使用工作流自带的 `GITHUB_TOKEN` 和仅发布任务拥有的 `contents: write` 权限。

也可安装 [GitHub CLI](https://cli.github.com/) 并运行一次 `gh auth login`，之后用本地工具触发：

```powershell
.\scripts\ci.ps1                # 构建并发布当前版本
.\scripts\ci.ps1 -BuildOnly     # 只构建，不创建 Release
.\scripts\ci.ps1 -Prerelease    # 构建并标记为预发布
```

### CI 签名

在仓库 Settings → Secrets and variables → Actions 中配置以下四个 Repository secrets：

| Secret | 内容 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | 签名 keystore 文件的 Base64 字符串 |
| `ANDROID_KEYSTORE_PASSWORD` | keystore 密码 |
| `ANDROID_KEY_ALIAS` | 密钥别名 |
| `ANDROID_KEY_PASSWORD` | 密钥密码 |

例如在 PowerShell 中将现有签名文件编码并复制到剪贴板，粘贴到 Secret 值中：

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes('C:\path\to\release.jks')) | Set-Clipboard
```

也可使用 GitHub CLI 一次性配置（密码以隐藏输入询问；同名 Secrets 会更新）：

```powershell
.\scripts\configure-ci-signing.ps1 -KeystorePath 'C:\path\to\release.jks' -KeyAlias 'release'
```

CI 在构建期间使用临时签名文件，任务结束后会清理。正式构建和手动只构建任务都要求四个签名 Secrets 齐全。三个 APK 均须通过 Android SDK 的签名校验，且各自只有一个签名者，其证书 SHA-256 须与 `scripts/verify-android-signing.sh` 中记录的正式证书一致。发布任务会对下载的 APK 重新校验，缺少签名配置或校验失败时会停止发布。PR 构建使用测试签名，跳过正式签名校验。

发布回归测试覆盖附件校验、草稿重试、已有版本保护、标签匹配，以及缺少签名配置或 APK 签名异常时停止发布。运行 `python -m unittest discover -s test -p ci_release_test.py -v`。Windows 可通过 `BASH_FOR_TESTS` 指定 Git Bash。

工程保留 Flutter 生成的 iOS、Windows、Web 平台目录，但此次交付目标是 Android。其他平台未做发布验证；Web 还受控制器 CORS 与浏览器混合内容限制。

## 验证与截图

自动化测试覆盖 URL 校验、Bearer 认证、中文/特殊字符编码、接口错误、HTTP/WebSocket 通信、订阅节点读取与测速、旧内核批量测速兼容、切换失败时保留原节点，以及首次配置、本地持久化、手机布局、搜索和日志操作。流量测试覆盖时间差换算、嵌套代理链、重复连接去重、新建与关闭连接、计数器重置、断流与超时清理，以及三种布局的实时更新和 320 宽屏幕放大字体后的排版。策略组跳转测试覆盖三种布局、独立按钮和已选中卡片再次点击、清除过滤并显示全部成员、保持当前选择、尚未加载的远处隐藏组、向上跳转、上千节点前的末尾短组定位、高亮消失后位置稳定、键盘收起，以及跳转中离开页面。通知测试覆盖连续替换、自动消失、关闭和滑动收起。网络回归测试使用本地模拟控制器；另外已在 Android 模拟器上连接实际控制器，完成 104 个节点的批量测速流程验证。

可选截图工具（字体使用机器上的 CJK 字体文件）：

```sh
flutter test test/preview_capture.dart --dart-define=PREVIEW_FONT=C:/Windows/Fonts/msyh.ttc
```

截图输出到 `screenshots/`。`setup.png` 是首次配置界面；其他面板截图使用仅存在于 `test/support/` 的测试数据，测试数据不会打入 App。
