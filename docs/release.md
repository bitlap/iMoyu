# 测试与发布

## 日常检查

推送到 main、develop 或向这两个分支提 PR 时，[Flutter CI](https://github.com/bitlap/iMoyu/actions/workflows/flutter-ci.yml) 先检查模块依赖、版本说明、变更范围和发布脚本。仅修改已知文档时跳过 Flutter。其余改动并行执行格式与静态分析、Flutter 全量测试。依赖须与 pubspec.lock 一致。

推送版本标签或手动运行 Flutter CI 时，额外在 macOS 验证 SQLite 迁移、回滚、重开和删除，再构建 iOS 模拟器应用。标签格式为 `v主版本.次版本.修订号`，须与 pubspec.yaml 一致。普通提交不使用签名凭证。

本地按[贡献指南](../CONTRIBUTING.md)运行应用测试，在项目根目录补充执行以下命令。

```sh
node scripts/test_ci_scope.cjs
python3 -B -m unittest discover -s scripts
python3 -B scripts/check_project.py
actionlint
```

## GitHub 草稿

1. 修改 pubspec.yaml 的版本号，为该版本新增 `changelog/版本号.md`。首行使用 `# 摸鱼鱼 版本号`，正文列出面向用户的变化。
2. 合入 main 后，Release Drafter 同步当前版本的中文草稿。手工创建的草稿、带附件的草稿和已发布版本会保留。修改自动草稿的正文请改版本文件。
3. 发布前确认对应提交已通过完整检查并完成真机验证。维护者自行决定何时发布草稿，推送代码不会上传 TestFlight。

## TestFlight

在 GitHub 的 ios-release 环境中限制允许发布的分支与标签，并配置以下 Secrets。描述文件使用 App Store 分发类型，参与构建的目标须属于同一团队且匹配同一张证书。

| Secret | 用途 |
| --- | --- |
| IOS_DISTRIBUTION_CERTIFICATE_BASE64 | 含私钥的 Apple Distribution p12，Base64 编码 |
| IOS_CERTIFICATE_PASSWORD | p12 的密码 |
| IOS_APP_PROFILE_BASE64 | org.bitlap.moyuyu，含 HealthKit，恢复屏幕使用时间后另需 Family Controls |
| IOS_WIDGET_PROFILE_BASE64 | org.bitlap.moyuyu.PunchWidget |
| IOS_REPORT_PROFILE_BASE64 | 仅启用屏幕时间时需要 org.bitlap.moyuyu.WorkReport，含 Family Controls 分发权限 |
| ASC_KEY_ID、ASC_ISSUER_ID | 有上传权限的 App Store Connect 团队密钥标识 |
| ASC_PRIVATE_KEY | 对应的 p8 原文，保留换行 |

所用描述文件均需 Base64 编码。不要把密钥、描述文件和真实日记放入仓库或构建日志。

从 Actions 手动运行 iOS TestFlight，选择 main 或与版本对应的 v 标签。默认仅供内部测试，该构建不能转为外测或上架。需要后续外测时，在生成新构建前取消 internal_only。首次上传前请确认 App Store Connect 中已建好应用。

流程复用完整 CI，按工作流运行序号生成构建号，验证归档与导出 IPA 的所有目标签名、权限、版本后才上传。临时证书、密钥和描述文件在结束时清理，仅保留 7 天的调试符号。已上传后若需新构建，请重新触发工作流以取得新的运行序号。

上传后在 App Store Connect 检查处理结果、合规状态、测试说明和测试组。真机回归覆盖通知打卡、锁屏组件、睡眠、地图和微信图片分享。流程不会自动提交审核或上架。

## 本地内测

首次发布需在 App Store Connect 建立应用记录。启用屏幕使用时间时，主应用和 WorkReport 都需由账号持有人申请 Family Controls 分发权限，批准后重新生成两个描述文件。仅开发权限无法用于 TestFlight。

1. 先在 [App Store Connect](https://appstoreconnect.apple.com/apps) 核对应用、现有构建、内部组和待处理上传。手动构建号使用 1 至 999，选择高于同版本已有构建的号码。该版本已使用 CI 号段时继续用 CI。
2. 执行本文的检查和贡献指南中的命令，模拟器构建后运行 `bash scripts/test_ios.sh` 检查通知打卡和隐私清单。
3. 推荐使用隔离签名。通过环境变量或仓库外的 `~/.config/imoyu/release.json` 提供 `APPLE_TEAM_ID`、`ASC_KEY_ID`、`ASC_ISSUER_ID`、`ASC_KEY_PATH` 及 `IOS_APP_PROFILE_PATH`、`IOS_WIDGET_PROFILE_PATH`（仅开启屏幕时间时另传 `IOS_REPORT_PROFILE_PATH`），路径指向 p8 和各目标的 mobileprovision 文件。
4. 将下文的 `IOS_SIGNING_CONFIG` 配置好后，用选定构建号运行 `python3 -B scripts/release_ios.py --dry-run --build 1`。通过后核对提交，在已授权内测时使用同一号码和 `--upload-internal` 替代 `--dry-run`。输出位于 build 下独立目录，避免在上传状态不明时重复执行。
5. 回读 Apple 处理结果、合规、有效期和内测组，核对 [测试说明](../changelog/testflight/) 对应的版本与实际功能，再保存至该构建的简体中文测试说明并回读。记录真机安装及回归结果。TestFlight 阶段保留 GitHub 草稿。

## 本机隔离签名

`release.json` 是以环境变量名为键、字符串为值的对象，环境变量优先。将 `IOS_SIGNING_CONFIG` 指向仓库外的签名 JSON 路径。可复用同一团队的 iAssets 签名配置，描述文件仍需使用 iMoyu 自己的。配置示例如下。

```json
{
  "certificate": "/absolute/path/distribution.cer",
  "private_key": "/absolute/path/distribution-key.pem",
  "intermediates": ["/absolute/path/wwdrg3.cer"]
}
```

仅使用当前用户持有、权限为 0600 或更严格的 PKCS#8 私钥。配置文件只写路径，凭据不要提交。配置隔离签名后，脚本会创建临时钥匙串，试签、验签并核对团队和描述文件。失败即停止。与 iAssets 共用本机签名锁，归档和导出按证书指纹签名，结束后移除临时钥匙串。未配置隔离签名的机器仍使用系统钥匙串。

- `--dry-run` 校验配置，隔离模式下会执行真实试签，不创建应用归档。
- `--verify-export` 在临时目录中归档和导出 IPA，完成校验后清理，不需要 App Store Connect 密钥，不上传。
- `--upload-internal` 才会上传内测。上述命令都需指定 `--build`，例如 `python3 -B scripts/release_ios.py --verify-export --build 2`。

## 恢复屏幕使用时间

0.1.0 内测只签署 Runner 和 PunchWidget。恢复前先取得 Apple 批准，更新主应用与 WorkReport 描述文件，再按以下步骤重新启用。

1. 给 Runner 重新添加 WorkReport 目标依赖和 Embed ExtensionKit Extensions 阶段，嵌入 WorkReport.appex。源码和扩展目标仍在工程中。
2. 在 Runner.entitlements 中恢复布尔权限 `com.apple.developer.family-controls`，发布脚本将自动要求三份描述文件。为 Runner 的全部构建配置添加 Swift 编译条件 `IMOYU_SCREEN_TIME`。
3. 将 lib/config/features.dart 中的 screenTimeEnabled 改为 true，更新测试说明和隐私政策，清理后重新构建并真机验证。

## 首次建档与屏幕使用时间权限

在 [App Store Connect 新建应用](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/)时选择 iOS，名称填「摸鱼鱼」，主要语言选简体中文，Bundle ID 为 `org.bitlap.moyuyu`，SKU 建议 `imoyu-ios`。确认名称可用后再建档。

由账号持有人按 [Apple 的 Family Controls 分发要求](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement)分别申请主应用和 Device Activity Report 扩展。下面是按当前实现整理的英文用途说明，申请前应与实际功能核对。

**主应用 · org.bitlap.moyuyu**

> iMoyu is a personal workday journal. An individual can optionally authorize Screen Time on their own iPhone and select apps, categories or websites to review during their work hours. The app uses individual authorization and the system activity picker. It does not block apps, manage other devices or share activity with employers. Screen Time totals are not used for scoring, stored in the journal or included on shared images.

**报告扩展 · org.bitlap.moyuyu.WorkReport**

> The Device Activity Report extension renders the user's selected intervals on device. It shows activity duration, hourly usage, pickups and notifications so the user can reflect on their own workday. The extension does not send usage data to a server or export it to the host app. The user can revoke authorization in iOS settings.
