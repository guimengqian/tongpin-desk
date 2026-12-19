# 同频工位 · Tongpin Desk

> 你有工位，它也有。你在干活，它陪你干；你想摸鱼，它比你还会。

一款住在 macOS 桌面上的 AI 工作搭档。它坐在自己的双屏工位前，跟着你的键鼠节奏工作：给它一杯咖啡，它喝完继续干；拍一下催它开工，也能切成蹦迪、划水、吃瓜和小骨头打架。你可以打字交给它任务，配置自己的模型与飞书机器人，还能让它去附近朋友的 Mac 桌面串门带话。

当前版本 **0.13.2** · **macOS 12+** · **Apple Silicon** · 原生 **Objective-C++ / AppKit**

**[下载当前版本](https://github.com/guimengqian/tongpin-desk/releases/tag/v0.13.2)** · [使用方法](#使用) · [模型与飞书](#模型与飞书) · [串门带话](#串门带话) · [从源码构建](#构建与检查)

## 桌面上的小搭档

<table>
  <tr>
    <td align="center"><img src="Resources/DeskArt/neutral.png" width="240" alt="多栋的双屏工位"><br>多栋</td>
    <td align="center"><img src="Resources/Characters/nailong/DeskArt/neutral.png" width="240" alt="奶龙的双屏工位"><br>奶龙</td>
    <td align="center"><img src="Resources/Characters/usagi/DeskArt/neutral.png" width="240" alt="乌萨奇的双屏工位"><br>乌萨奇</td>
  </tr>
</table>

角色素材的权利归各自权利方，详见文末的「素材与许可」。

## 可以一起做什么

| 玩法 | 桌宠会做什么 |
| --- | --- |
| 同频工作 | 坐在笔记本与大显示屏前，跟随键鼠节奏切换工作状态 |
| 咖啡与互动 | 摸头、碰爪、喂饼干、拍一下催开工，奖励咖啡后喝完继续工作 |
| 表情包小剧场 | 蹦迪、划水、摸鱼、躺椅、吃瓜、崩溃、拿小骨头叫阵 |
| 工位随你摆 | 拖动位置，放大缩小；支持双指捏合和 ⌘ + 滚轮 |
| AI 任务与飞书 | 使用你自己的模型与机器人，读取授权文档、查询群聊、确认后发消息 |
| 串门带话 | 在双方接待后，把角色和一句话送到附近朋友的 Mac，查看带话回执 |
| 独立小游戏 | 纸团投篮，以及一起办《末班小报》的叙事小游戏 |

桌宠窗口、动作状态机、任务执行器和飞书适配器均在本项目内实现。首次运行没有预设模型密钥或机器人账号。

## 使用

启动应用后，点菜单栏图标，或右键角色打开菜单。

- **切换角色**：多栋、奶龙、乌萨奇；每个角色包含身体、工作动作、喝咖啡和七种小剧场。
- **工位大小**：放大、缩小或预设尺寸；支持双指捏合和 ⌘ + 滚轮，范围为 90–450 点。
- **互动与小游戏**：摸头、碰爪、饼干、拍一下开工、奖励咖啡、纸团投篮。也可直接点击角色和对应道具。
- **表情包小剧场**：蹦迪、划水、摸鱼、躺椅、吃瓜、崩溃、小骨头打架，可点角色互动或每 20 秒轮播。
- **一起办《末班小报》**：独立叙事小游戏。
- **交给桌宠办任务…**：输入任务、查看执行记录、停止任务、确认或拒绝外部写操作。
- **模型与机器人设置…**：配置模型，添加、测试、切换或删除自己的飞书机器人。
- **串门带话…**：把角色和一句带话送到朋友的 Mac 桌面，支持附近连接或隔空投送。

拖动角色可移动工位。桌宠浮窗不获取键盘焦点，透明区域可以点击穿透；主动打开任务或设置窗口时才进入文字输入。精确键鼠反馈使用只监听的事件 tap，可在菜单申请系统输入监控权限；未授权时仍可手动切换状态。

## 模型与飞书

在「模型」页填写 OpenAI 兼容 API 基础地址、模型 ID 和 API Key。执行器使用 `/chat/completions` 和工具调用；模型服务需支持这两个能力。远程服务使用 HTTPS，本机 localhost 模型可使用 HTTP。工作状态指令无需配置模型即可执行。

在「飞书机器人」页选择「＋ 添加自己的机器人…」，填写配置名称、飞书自建应用 App ID 和 App Secret，保存后测试连接。应用需启用机器人能力并发布；根据使用的接口，在飞书开放平台配置机器人可见群、文档访问和消息权限。测试连接会查询机器人身份，不发送消息。

当前适配器支持查询机器人身份、列出最多 50 个可见群、读取机器人有权限的 docx 正文，以及向明确的 chat_id/open_id 发送文本。发消息前，任务窗口展示完整内容、机器人和接收对象，点击确认后执行。机器人权限与用户个人飞书登录权限分别生效。

任务输入和工具返回的内容会发给你配置的模型服务。API Key 和 App Secret 存在本机钥匙串 `BeagleDesk.UserCredentials`；公开配置与任务记录存放于 `~/Library/Application Support/BeagleDesk`。更新现有配置时，密钥留空表示保留；更换模型服务或 App ID 时须输入对应的新密钥。

当前任务层支持模型回复和已注册工具，不包含任意 shell、其他应用自动化或飞书入站消息订阅。

## 串门带话

双方安装并启动同频工位。菜单打开「串门带话…」；把主宠拖过整个桌面的左右外侧，也会打开这个窗口。拖动不会自动发送。

首次使用，双方勾选「开启附近串门与接待」，开启 Wi-Fi 和蓝牙；系统询问时允许本地网络访问。应用记住这个开关，之后启动会恢复选择。

1. 选朋友、写句话，点「发送带话」。角色和动作默认跟随当前桌宠，也可修改。内容最多 500 字、昵称最多 32 字；计数按 UTF-16，部分表情符号会占多字。
2. 首次连接会自动请求接待；双方核对同一个六位码，朋友点「接待」，宠物就自动带话过去。接待一次后，本次连接中的后续带话可以直接发送。
3. 朋友桌面出现独立访客，不占用键盘焦点。可拖动、滚动读完、点「看过了」或「送它回家」；发送方看到送达、看过和回家的回执。

等待接待时点「取消等待」可继续修改；对方不接待、超时、断线或发送失败时保留文字。取消后即使连接稍后成功，也不会发送这次带话。关闭串门结束连接；下次启动也保持关闭。

也可点「隔空投送…」，由系统选择朋友的 Mac；对方接收后打开 `.bdvisit` 带话文件。也能先「导出带话文件…」再传给朋友。文件在创建后 15 分钟内有效，接收方需要安装本应用；这种方式没有在线回执。

每台电脑最多同时接待 3 只访客，10 分钟自动回家，锁屏时隐藏。访客只携带文字、已注册角色和动作，不调用任务执行器。附近连接使用系统加密传输；六位码供人工核对，不等于完整身份认证。

当前支持附近的 Mac，没有互联网中继、Windows 或手机接收端。协议、原生访客界面与本机两个真实传输端点的发现／连接／回执已验证；尚未完成两台实体 Mac 的验证，系统隔空投送选择及取消也仍需实机验证。

## 构建与检查

需要 Apple Silicon Mac、macOS 12+ 和 Xcode Command Line Tools。角色帧已放在 Resources 中，常规构建无需重新生成素材。

想直接试用，可以在 [Releases](https://github.com/guimengqian/tongpin-desk/releases/tag/v0.13.2) 下载 `TongpinDesk-0.13.2-macOS-arm64.zip`，解压后把「比格工位.app」放入应用程序目录。应用中的显示名为「同频工位」。当前包为 ad-hoc 签名，未做 Apple Developer ID 签名或公证，macOS 可能提示无法验证开发者；请自行确认来源后，按系统提供的打开方式处理。

从源码开始：

```sh
git clone https://github.com/guimengqian/tongpin-desk.git
cd tongpin-desk
```

```sh
./build.sh
open -g 'build/比格工位.app'
```

构建脚本编译 Objective-C++、运行任务执行器与串门协议检查、组装资源并进行 ad-hoc 签名。应用显示名为「同频工位」；目前构建文件名保留「比格工位.app」。

导出角色验证画面：

```sh
mkdir -p build/character-review
build/check characters "$PWD/build/character-review"
```

原生设置与任务窗口的测试位于 `Tests/panel.mm`，使用临时配置和模拟传输；任务层测试位于 `Tests/tasks.mm`。串门协议检查为 `Tests/visits.mm`，原生访客与输入检查为 `Tests/visit-panel.mm`；后者使用模拟传输并检查焦点和鼠标保持。

`Tests/visit-wire.mm` 是手动运行的真实本机传输检查，只邀请本轮唯一名称的两个测试端点，不接待或发送给其他设备。为避免构建时启动发现服务，不在常规构建中运行：

```sh
clang++ -std=c++17 -fobjc-arc -O2 -ISources Sources/VisitCore.mm Sources/NearbyVisits.mm Tests/visit-wire.mm -framework Cocoa -framework CoreGraphics -framework MultipeerConnectivity -o build/visit-wire
build/visit-wire build/wire-verification.json
```

## 扩展

- `Sources/main.mm`、`DeskInput.mm`：浮窗、菜单、拖动缩放、输入反馈。
- `Sources/DeskState.hpp`、`Scenes.hpp`、`Play.hpp`：工作节奏、小剧场与互动状态。
- `Sources/Characters.mm`：角色注册；`Resources/DeskArt` 和 `Resources/Characters/<id>/DeskArt`：透明动画帧。
- `Sources/TaskEngine.h/.mm`：配置、凭据、模型工具循环和执行确认；`TaskPanel.mm`：原生任务与设置窗口。
- `Sources/VisitCore.h/.mm`：带话格式验证、去重和回执；`NearbyVisits.h/.mm`：附近发现、邀请与加密连接；`VisitPanel.h/.mm`：原生带话窗口、访客和隔空投送文件。
- 新渠道实现 `BDConnector` 并通过 `registerConnector:factory:` 注册；未知写工具默认要求确认。
- `Concepts/Characters` 与 `Tools/prepare_art.py`、`prepare_scenes.py`：角色 SVG rig 和帧生成器，环境变量 `BD_CHARACTER` 选择角色。

## 素材与许可

本仓库公开当前版本的源码、角色素材与生成工具，尚未指定代码开源许可证。公开可见不等于获得任意使用或再分发授权。

多栋、奶龙、乌萨奇等角色的 IP 权利属于各自权利方，本项目不是相关 IP 的官方产品，也不提供角色授权。角色图片、动画帧、SVG 和安装包中的素材需要与代码分别处理；再分发或商业使用前，应取得相应授权，或替换为原创／已获授权角色。第三方代码与依赖同样需遵守各自许可证。
