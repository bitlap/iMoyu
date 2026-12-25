<p align="center">
  <img src="ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png" width="84" alt="摸鱼鱼图标">
</p>
<h1 align="center">iMoyu · 摸鱼鱼</h1>
<p align="center">今天摸了多久鱼，开了多少会，又花了多少时间在路上？</p>
<p align="center">
  <a href="#界面预览">界面预览</a> · <a href="#本地运行">本地运行</a> ·
  <a href="DESIGN.md">设计规范</a> · <a href="CONTRIBUTING.md">参与贡献</a> · <a href="docs/release.md">测试与发布</a> ·
  <a href="https://github.com/bitlap/iMoyu/issues">问题反馈</a>
</p>
<p align="center">
  <a href="https://github.com/bitlap/iMoyu/actions/workflows/flutter-ci.yml"><img src="https://github.com/bitlap/iMoyu/actions/workflows/flutter-ci.yml/badge.svg" alt="Flutter CI"></a>
  <img src="https://img.shields.io/badge/iOS-15%2B-171717" alt="最低支持 iOS 15">
  <img src="https://img.shields.io/badge/Flutter-3.50.3-087F70" alt="开发环境 Flutter 3.50.3">
  <a href="LICENSE"><img src="https://img.shields.io/badge/许可证-BSD--3--Clause-087F70" alt="BSD 三条款许可证"></a>
</p>

摸鱼鱼是一款用 Flutter 和 Swift 开发的开源 iPhone 打工日记。上班时点一下打卡，下班前勾选今天做过的事，就能生成一张「摸鱼鉴定书」。周末翻开日历，看看哪天最忙，哪些事最耗精力。

无需注册，日记保存在本机。项目目前处于开发阶段，可从源码运行。

## 界面预览

| 今日打卡 | 记一笔 | 搜索行为 | 压力明细 |
| :---: | :---: | :---: | :---: |
| ![今日打卡](docs/images/today.png) | ![常用行为](docs/images/record.png) | ![搜索开会](docs/images/search.png) | ![工作压力构成](docs/images/pressure.png) |

| 心情日历 | 打工周报 | 打卡提醒 | 分享鉴定图 |
| :---: | :---: | :---: | :---: |
| ![心情日历](docs/images/calendar.png) | ![打工周报](docs/images/weekly.png) | ![提醒时间](docs/images/reminders.png) | ![分享预览](docs/images/poster.png) |

截图使用示例数据。点开图片可查看大图。

## 从早到晚怎么用

- **出门前**　在「我的」设置上下班时间、午休和通勤方案。上下班可分别设置提前提醒和重复日期，支持跨夜班次。
- **到公司**　从首页、快捷指令或锁屏小组件打卡。长按打卡提醒也能直接选择上班或下班，轻点通知只打开应用。授权定位后自动获取城市和天气。在「我的 → 打卡设置」开启自动通勤，搜索小区和公司，点地图标记或列表选中并保存后，打卡会自动带入地图估时。
- **工作间隙**　在 64 项行为和状态中搜索「开会」，区分「连环开会」和「开会走神」。近期常用项会排在前面。
- **下班时**　看看今天的摸鱼指数、估算时长和带薪摸鱼金额。生成图片后，可通过系统分享面板选择微信，或保存到相册再发朋友圈。分享前可隐藏城市和金额。
- **周末**　按日期回看心情与评分快照。周报汇总压力趋势、常见状态、通勤时间和按时薪折算的时间成本，没记录的日子不计入均值。

## 分数怎么看

摸鱼时长来自勾选的行为，工资条只需填写月薪，按本月周一至周五的天数和每日计划净工时折算时薪，不计节假日调休。例如时薪 60 元，估计摸鱼 20 分钟，对应 20 元。换算结果仅供娱乐。

工作压力单独计算。任务赶工、沟通协调、休息被占和情绪消耗各最多 35 分，总分上限 100 分。比如临时救火加 22 分、反复改稿加 14 分，同属任务赶工，合计按 35 分计。点开压力明细可以逐项核对。分数用于个人回顾，不用于医学判断或绩效考核。

## 点评怎么读

首页显示一句点评，鉴定书和历史详情可以展开查看依据。点评在本机生成，评分规则保持不变。

- **工作节奏**　结合勾选的行为、好事、心情和天气。完整打卡后对照当日排班计算净工时，跨夜班次按次日下班处理。两班之间可扣除上次回程与本次去程，剩余时间并不代表实际休息时长。
- **近期变化**　只回看该日期之前的 7 天。同一指标至少有 3 天记录才比较均值。重复出现的压力来源会单独提示。周报统计超过计划工时的天数和记下好事的天数。
- **隐私边界**　工资仅在当前会话参与折算。睡眠点评在睡眠卡片内显示。私人点评不写入导出文件或分享图，分享文案只参考图片中已有的统计数字。

## 数据与权限

[隐私政策](docs/privacy.md) · [反馈问题](https://github.com/bitlap/iMoyu/issues)

| 功能 | 数据去向 |
| --- | --- |
| 日记与设置 | 日记使用本地 SQLite 存储。数据管理支持导出 JSON，目前不支持导入。导出文件包含城市、打卡时间等日记内容，不含常用地址和月薪，请妥善保管。 |
| 城市与天气 | 在使用期间定位，日记不保存定位坐标。向 [Open-Meteo](https://open-meteo.com/) 查询城市名，再用城市中心坐标查询天气。拒绝定位仍可打卡。 |
| 通勤路线 | 搜索时向 Apple 地图发送关键词和所选城市。开启自动通勤并保存后，在前台向 Apple 地图发送起终点坐标或旧版地址、出行偏好与计划时间。默认使用地图推荐，也可指定常用方式。估时不代表实际行程，不持续跟踪位置。查询失败自动重试。 |
| 睡眠与作息 | 在「我的 → 睡眠与作息」主动连接 Apple 健康。按醒来日期选取最长睡眠，合并重叠片段，间隔不超过 90 分钟的片段归为同一次睡眠，空档不计时。醒来时间是估计值。仅在首页与历史详情临时展示，不参与评分、存储或分享。 |
| 屏幕使用时间 | 0.1.0 内测版已关闭，保留源码，安装包不包含用量报告扩展。 |
| 提醒与相册 | 提醒使用本地通知。保存鉴定图时申请相册写入权限。 |

## 本地运行

在 macOS 上安装 Xcode、iOS 模拟器和 Flutter。开发环境使用 Flutter 3.50.3、Dart 3.14.3。主应用最低支持 iOS 15，快捷指令需要 iOS 16，锁屏打卡组件需要 iOS 17。长按锁屏 → 自定 → 锁定屏幕 → 轻点时钟下方的组件栏，找到「摸鱼鱼」。单格可选上班或下班，双格「摸鱼鱼打卡」同时显示两个按钮。

```sh
git clone https://github.com/bitlap/iMoyu.git
cd iMoyu
flutter pub get
open -a Simulator
flutter run
```

真机调试请先复制签名示例，将本地文件中的 YOUR_TEAM_ID 替换为自己的开发团队标识。

```sh
cp ios/Config.example.xcconfig ios/Config.xcconfig
open ios/Runner.xcworkspace
```

在 Xcode 中为 Runner 和扩展选用可签名的应用标识，扩展分别保留 `.WorkReport` 和 `.PunchWidget` 后缀。Runner 还需启用 HealthKit。恢复屏幕使用时间时请按[发布指南](docs/release.md)配置分发权限。请勿提交本地签名文件。

睡眠读取和微信分享还需在已授权、安装微信的 iPhone 上验证。模拟器可用于检查页面、评分和历史记录。

## 参与开发

请先阅读[贡献指南](CONTRIBUTING.md)和[设计规范](DESIGN.md)。普通问题可在 [Issues](https://github.com/bitlap/iMoyu/issues) 提交，涉及隐私或安全的问题请按[安全说明](SECURITY.md)私下联系。

本项目采用 [BSD 三条款许可证](LICENSE)。感谢 [Flutter](https://flutter.dev/)、[material_ui](https://pub.dev/packages/material_ui) 和 [Open-Meteo](https://open-meteo.com/)。
