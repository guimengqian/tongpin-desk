---
name: 同频工位 / BeagleDesk
description: 透明角色与完整工位，配合克制、清晰的原生 macOS 操作窗口。
colors:
  mascot-outline: "#231815"
  mascot-white: "#ffffff"
  dong-fur: "#d59d5f"
  nailong-body: "#ffd849"
  nailong-belly: "#fff0b9"
  nailong-outline: "#79502b"
  usagi-body: "#fff3ca"
  usagi-pink: "#ffb9cd"
  usagi-outline: "#493027"
  work-prop-ink: "#251917"
  play-ink: "#493b32"
  play-cream: "#fff0d4"
  play-mint: "#9eb6a1"
  play-coral: "#db8c73"
  play-gold: "#e0ab69"
  screen-sage: "#c6d9d6"
  screen-ink: "#54676b"
  screen-paper: "#fff8e9"
  screen-soft: "#a2b6b7"
  keyboard-accent: "#dab270"
  hud-ink: "color(srgb 0.23 0.20 0.17 / 1)"
  hud-outline: "color(srgb 0.23 0.20 0.17 / 0.68)"
  hud-fill: "color(srgb 0.995 0.966 0.907 / 1)"
  hud-track: "color(srgb 0.81 0.78 0.71 / 1)"
  hud-target: "color(srgb 0.57 0.72 0.59 / 1)"
typography:
  task-title:
    fontFamily: "AppKit system font"
    fontSize: "22pt"
    fontWeight: 600
  settings-title:
    fontFamily: "AppKit system font"
    fontSize: "20pt"
    fontWeight: 600
  input:
    fontFamily: "AppKit system font"
    fontSize: "14pt"
    fontWeight: 400
  body:
    fontFamily: "AppKit system font"
    fontSize: "13pt"
    fontWeight: 400
  secondary:
    fontFamily: "AppKit system font"
    fontSize: "12pt"
    fontWeight: 400
  transcript-heading:
    fontFamily: "AppKit system font"
    fontSize: "12pt"
    fontWeight: 600
  hud:
    fontFamily: "AppKit system font"
    fontSize: "12pt"
    fontWeight: 500
rounded:
  hud-bubble: "10pt"
  hud-track: "2.5pt"
  hud-target: "3pt"
  hud-pointer: "2pt"
spacing:
  input-inset: "8pt"
  transcript-inset: "12pt"
  window-margin: "24pt"
components:
  native-command:
    height: "30pt"
  native-settings-action:
    height: "32pt"
  native-form-field:
    typography: "{typography.body}"
    width: "492pt"
    height: "28pt"
  task-transcript:
    typography: "{typography.body}"
    width: "552pt"
    height: "342pt"
    padding: "{spacing.transcript-inset}"
  task-input:
    typography: "{typography.input}"
    width: "552pt"
    height: "72pt"
    padding: "{spacing.input-inset}"
  hud-bubble:
    backgroundColor: "{colors.hud-fill}"
    textColor: "{colors.hud-ink}"
    typography: "{typography.hud}"
    rounded: "{rounded.hud-bubble}"
---

# Design System: 同频工位

## Overview

**Creative North Star: "同频工位"**

角色有自己的完整工位，陪伴感来自身体姿态、手爪与道具的接触，以及工作节奏的呼应。桌面上保留透明背景、清晰轮廓和少量暖色道具，让用户在很小的显示尺寸下仍能认出角色与动作。

任务和设置窗口以操作为主：标题、状态、正文和辅助说明逐层减弱，使用 AppKit 系统字体、语义颜色和标准控件。角色的趣味集中在透明桌宠及短暂回应中；操作窗口保持原生、克制、可读。

本文记录当前源码和已核对截图。前言中的尺寸单位表示 AppKit 逻辑点；原生语义颜色、控件外观、动画与坐标空间在 `.impeccable/design.json` 的 extensions 中补充。系统颜色以 NSColor API 为准，不固定为截图中的浅色值。

**Key Characteristics:**

- 透明背景、完整角色、共用工位坐标。
- 暖色身体与深色圆头描边，缩小时保持可识别的轮廓。
- 原生系统字体、语义颜色、标准控件与焦点反馈。
- 完整可滚动的确认内容，正文结果高于审计信息的视觉层级。
- 短暂、由状态驱动的动作，并尊重 macOS 减少动态效果设置。

## Colors

固定的插画色负责角色辨识和道具层次；操作窗口由 macOS 动态解析语义颜色。

### Primary

- **多栋毛色**：`dong-fur` 配合 `mascot-white`，构成多栋的身体与面部辨识。
- **奶龙金黄**：`nailong-body` 配合 `nailong-belly`，保留圆头、绿色虹膜、奶油色肚皮与短爪。
- **乌萨奇奶油黄**：`usagi-body` 配合 `usagi-pink`，保留细长粉色内耳、连贯豆子形身体、粉色腮红和细小手脚。正面不添加腹部色块或可见尾巴。
- **键盘暖色反馈**：`keyboard-accent` 是默认输入反馈色，仅用于工位的事件提示。

### Secondary

- **纸张与小物**：`play-cream`、`play-mint`、`play-coral`、`play-gold` 分别用于纸、篮子或贴纸、爱心和饼干。
- **显示器内容**：`screen-sage`、`screen-ink`、`screen-paper`、`screen-soft` 表达浅底、深字、纸面与次要内容，保持低密度的示意信息。
- **短暂回应**：`hud-fill`、`hud-ink` 与 `hud-outline` 构成暖色提示气泡；`hud-track` 与 `hud-target` 只用于小游戏瞄准条。

### Neutral

- **插画深描边**：多栋使用 `mascot-outline`，奶龙使用 `nailong-outline`，乌萨奇使用 `usagi-outline`；动态手臂沿用各自角色描边，杯子使用 `work-prop-ink`，小游戏道具使用 `play-ink`。
- **原生主文字**：`NSColor.labelColor` 用于标题、表单标签、输入、任务正文、完整确认内容和结果。
- **原生次要文字**：`NSColor.secondaryLabelColor` 用于状态、辅助说明、空态和审计信息。
- **原生文本底色**：`NSColor.textBackgroundColor` 用于记录及输入文本视图。窗口、边框、按钮、选择态与焦点环由 AppKit 绘制。
- **原生错误**：设置错误使用 `NSColor.systemRedColor`，同时显示具体文字。

**The Native Color Rule.** 操作窗口使用 NSColor 语义颜色；浅色截图不能成为其永久色值。

## Typography

字体由 `NSFont.systemFontOfSize:weight:` 提供，跟随系统字体选择。前言中的数字权重是对应角色的机器可读标记；原生实现分别使用 regular、NSFontWeightMedium、NSFontWeightSemibold。没有自定义字距、行高或显示字体。

| 角色 | 用法 |
| --- | --- |
| `task-title` | 任务窗口标题「交给桌宠」。 |
| `settings-title` | 设置窗口标题「自己的模型，自己的机器人」。 |
| `input` | 多行任务输入；同尺寸 regular 字体也用于空态说明。 |
| `body` | 表单标签及字段、任务输入记录、工具结果、完整确认内容和最终结果。 |
| `secondary` | 状态、说明、快捷键提示、工具审计。 |
| `transcript-heading` | 「你 · 短任务 ID」的次要色小标题。 |
| `hud` | 桌宠回应文字，使用 Medium 字重。 |

系统按钮和分段控件保持 AppKit 默认字体。长内容依靠 NSTextView 的换行与滚动承载；不通过缩小字号隐藏内容。

**The Result Hierarchy Rule.** 任务结果使用正文主文字层级；工具审计使用次要小字，结果在记录末尾保持可见。

## Layout

### 透明桌宠

绘图逻辑画布为 360×270，源插画及交互定位共用 1280×960 的 4:3 主坐标。源角色 SVG 使用 560×560 局部空间；动态手臂、杯子及杯垫以平移（−9，65.4）和 1.2 倍缩放贴合烘焙工位。窗口尺寸、主坐标和角色局部坐标不能互换。

默认窗口宽度为 150 pt，高度按 4:3 四舍五入。用户可在 90–450 pt 范围缩放，预设宽度为 116、150、200、284 pt。初始位置在屏幕可见范围的右下角，右侧留 14 pt、底部留 8 pt；拖动和缩放都约束在屏幕可见范围。缩放以当前锚点定位。

角色、键盘、鼠标、显示器、笔记本与杯子构成一套共用空间。切换角色替换完整角色包，同时保留道具和交互点的对应关系。透明区域按绘图命中掩模穿透鼠标；拖动阈值为 3.5 pt。

### 原生窗口

任务窗口内容区为 600×720 pt，设置窗口为 560×700 pt，均为固定大小、带标题栏的可关闭和最小化窗口。标题栏不计入内容尺寸。截图像素取决于屏幕缩放比例，不能直接当作逻辑点。

任务窗口主体左右留白使用 `window-margin`。记录区位于（24，90），下方保留（24，444，552，96）的确认摘要，以及右侧拒绝、确认按钮。输入区位于（24，578）；清空、停止、提交置于底部（y=665）。记录及输入分别使用前言定义的尺寸和内边距。完整确认正文进入可滚动记录，接收方及渠道进入独立摘要。

设置窗口的分段选择位于（24，100，512，28），内页容器位于（12，136，536，480）。表单采用标签在上、字段在下的单列结构：局部 x=24，标签高 19 pt，字段顶端比标签 y 多 24 pt。模型字段 y=24/98/172；机器人字段 y=91/160/229。保存与测试靠右，删除或移除密钥靠左。底部状态位于（24，637，512，48）。这些是当前原生窗口的实际构图，不是网页断点或通用栅格。

## Elevation & Depth

桌宠及回应 HUD 使用非激活、透明、非不透明的浮动 NSPanel，明确关闭窗口阴影。层次来自角色描边、道具重叠和局部深浅色，而不是背后的卡片底板。HUD 位于桌宠之上一层。

任务和设置窗口使用标准 AppKit 窗口装饰与系统深度；代码没有自定义阴影。记录与输入容器使用 `NSBezelBorder`。不为原生窗口补写网页阴影值。

## Shapes

角色以完整身体轮廓为核心，多栋 SVG 的主描边为 10.5 个源坐标单位，奶龙与乌萨奇为 8，端点与连接均为圆形。身体、五官和手脚按各自官方参考重画；动作是身体与道具的协调。打字时奶龙与乌萨奇俯身接近键盘，保持短手臂比例。

HUD 气泡轮廓向窗口内缩 1 pt，以 `hud-bubble` 圆角和 1 pt 半透明描边围合。瞄准条、目标区和指针采用前言中的各自圆角。系统按钮使用 `NSBezelStyleRounded`；系统字段、分段选择和焦点环的具体圆角由 AppKit 决定。

**The Complete Character Rule.** 每个角色都保留完整身体、工作姿势、喝咖啡和七种小剧场；切换角色不能退化为头像或颜色替换。

## Components

### 角色与工位

| 角色 | 包路径 | 稳定辨识 |
| --- | --- | --- |
| 多栋 / `dong` | `DeskArt` | 白色与棕色身体、耳朵、尾部色块。 |
| 奶龙 / `nailong` | `Characters/nailong/DeskArt` | 圆头、绿眼睛、金黄身体、奶油色肚皮、短爪与龙尾。 |
| 乌萨奇 / `usagi` | `Characters/usagi/DeskArt` | 细长粉色内耳、豆子形身体、带高光的圆眼睛、斜线腮红、ω 形嘴与小手脚。 |

### 官方形象参考

本次角色修订对照了 [奶龙官方角色页](https://www.nailoong.com/ipStar/NaiLong/) 的全身图与官方二维形象，以及 [吉伊卡哇动画官方角色页](https://www.anime-chiikawa.jp/chara.html) 的乌萨奇图。参考图只存于 `.impeccable/references/` 用于核对，不打包进桌宠；运行素材由本项目 SVG 生成。

560×560 局部空间中的眼睛中心：奶龙（226，199）/（341，190），乌萨奇（223，282）/（321，282）。肩部基准：奶龙（185，367）/（398，367），乌萨奇（163，382）/（397，382）。杯口分别对准（291，267）和（274，323）附近的嘴部；手爪与杯把共用接触点。打字时身体纵向压缩并将头部向键盘方向移动，以俯身动作接触键盘。

默认角色为多栋。每个包都承载工作、打字、咖啡阶段和墨镜蹦迪、泳圈划水、偷刷手机、瘫椅摆烂、吃瓜看戏、崩溃冒烟。使用同一主坐标中的键盘、鼠标和道具接触点检查所有角色，尤其检查最小运行宽度下的轮廓与手爪位置。

### 任务记录与输入

记录是只读、可选择的 NSTextView，带纵向滚动条并随文本视图宽度换行。空态解释一个可直接执行的本地例子；用户输入、结果、审计使用 Typography 中的层级。刷新后滚动到记录末尾。

输入是 plain text 多行 NSTextView，按 ⌘↩ 提交。空白、超过 12,000 字、正在执行或正在测试时禁用提交；执行期间输入不可编辑，并启用停止按钮。仅用户主动打开任务窗口时获得输入焦点，透明桌宠始终不能成为 key/main window。

### 完整操作确认

待确认的完整消息或全部参数追加到记录末尾，长内容保持可滚动。独立摘要显示机器人和接收 ID/类型，或其他渠道与操作名称。发送使用「确认发送 / 不发送」，其他适配器使用「确认执行 / 不执行」。等待确认期间保留内容、禁用任务输入及配置修改；拒绝后正文结果与审计同时出现在记录中。

### 原生按钮、字段与设置导航

按钮使用 `NSButton` 和 `NSBezelStyleRounded`；任务按钮采用 `native-command` 高度，设置动作采用 `native-settings-action` 高度。主动作通过文案及右侧位置表达，保持系统启用、禁用、焦点和点击反馈。

表单字段使用 NSTextField，密钥使用 NSSecureTextField。字段上方始终有可见标签；占位文字只补充格式。错误状态包含说明文字和系统红色。测试或任务执行时冻结模型、机器人字段及相关动作，保留稳定的当前渠道。

「模型 / 飞书机器人」使用 native select-one NSSegmentedControl，内页为无标签、无边框的 NSTabView；渠道选择使用 NSPopUpButton。导航、字段和按钮均由 AppKit 管理键盘焦点与标准外观。

### 回应 HUD 与动作

普通回应高度为 30 pt、最小宽度为 84 pt；瞄准高度为 44 pt、最小宽度为 184 pt。宽度至少为测量文字宽度向上取整再加 22 pt。HUD 水平居中于工位上方并留 2 pt；顶部不足时移到工位下方，再约束到屏幕可见范围。常规 HUD 不接收鼠标，瞄准时才可点击。

动作依照当前输入节奏、工作状态和互动事件更新。咖啡动作持续 3.85 秒，手爪与杯把围绕同一接触点移动；轻推动作持续 1.55 秒，随后进入 5 秒工作反应。普通触摸反应持续 2.4 秒。小剧场采用 8 帧循环，轮播每 20 秒切换一次；新增“小骨头打架”，一只当前角色握着小骨头挥舞，另一只手握拳，点击后从每秒选取 4 帧临时提到 10 帧，2 秒后恢复。骨头与握持爪沿同一肩部支点摆动，保持接触。帧选择速度与绘制计时器是两个机制，不能把帧选择速率宣传为保证帧率。

尊重 `accessibilityDisplayShouldReduceMotion`：使用代表姿态与阶段性更新，抑制连续装饰重绘；瞄准移除运动指针，允许用户直接点选目标条。减少动态效果仍保留输入和状态反馈。

## Do's and Don'ts

### Do:

- Do 保持三个角色完整身体与共用工位接触点，按 4:3 比例缩放。
- Do 使用 AppKit 系统字体、语义颜色和标准焦点反馈。
- Do 把完整操作内容放入可滚动记录，把接收方和渠道放在确认摘要中。
- Do 让任务结果保持正文层级，审计使用次要层级，并核对记录末尾可见性。
- Do 在正常与减少动态效果两种模式下保留可理解的状态变化。
- Do 区分逻辑点、1280×960 主坐标和 560×560 角色局部坐标。

### Don't:

- Don't 把浅色截图的文字、窗口底色或系统控件外观硬编码为固定主题。
- Don't 给透明桌宠增加窗口阴影或不透明卡片底板。
- Don't 把角色切换实现为只有头像或身体颜色的替换。
- Don't 缩小确认字号、截断完整预览或让审计信息盖过最终结果。
- Don't 让透明桌宠或普通回应 HUD 抢走键盘焦点。
- Don't 把参考图接触表的预览底色写进运行时透明素材。
