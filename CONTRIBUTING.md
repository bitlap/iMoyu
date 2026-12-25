# 参与摸鱼鱼

欢迎改进记录体验、补充测试或修正文档。提交前请先搜索已有问题。较大的功能建议可先在 Issues 里描述使用场景。

## 目录

- `lib/main.dart` 只启动应用、装配主题和本地化。
- `lib/config/` 定义行为和稳定标识，`lib/utils/` 放通用计算。
- `lib/models/` 负责排班、评分、日记快照、睡眠与日周点评，保持纯 Dart。新增行为时同步检查 `config/catalog.dart`、`models/pressure.dart` 和旧数据兼容性。
- `lib/services/` 封装 SQLite 通道、地图、天气、提醒等外部操作，不依赖页面。
- `lib/widgets/` 按 home、journal、settings、share 分区，品牌和通用组件放在 common。仅首页内部用 part 共享私有页面状态。
- `scripts/` 维护 CI、发版校验和 TestFlight，流程见[发布说明](docs/release.md)。
- `ios/Runner/` 负责 SQLite、定位、通知和原生接口。
- `ios/PunchWidget/` 和 `ios/WorkReport/` 分别负责锁屏打卡和屏幕使用时间报告。
- `test/` 和 `tool/` 包含回归测试、原生数据库验证与图标生成工具。

## 提交前检查

按[本地运行](README.md#本地运行)准备环境。从 main 创建分支，尽量让每个拉取请求只解决一个问题。

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
flutter test --no-pub
mkdir -p build
swiftc ios/Runner/DiaryDB.swift tool/verify_database.swift -o build/checkdb
build/checkdb
flutter build ios --simulator --debug --no-pub
```

变更评分或存储时，请覆盖旧数据读取和历史快照。修改界面时请附使用虚构数据的截图。涉及系统权限时，注明测试设备、系统版本和未覆盖的情形。

提交请求时写清使用场景、改动和验证结果。维护者使用 Squash and merge 合并，以简短标题保留一条提交。

## 仓库信息

简介、首页和 Topics 由 `scripts/repository.json` 维护。具备仓库管理权限的维护者登录 GitHub CLI 后可运行 `python3 scripts/sync_repository.py` 同步并验证。脚本保留已有的其他 Topics。仓库管理权限无需提供给 CI。
