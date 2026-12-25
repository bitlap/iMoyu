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

在 GitHub 的 ios-release 环境中限制允许发布的分支与标签，并配置以下 Secrets。描述文件使用 App Store 分发类型，三个目标须属于同一团队且匹配同一张证书。

| Secret | 用途 |
| --- | --- |
| IOS_DISTRIBUTION_CERTIFICATE_BASE64 | 含私钥的 Apple Distribution p12，Base64 编码 |
| IOS_CERTIFICATE_PASSWORD | p12 的密码 |
| IOS_APP_PROFILE_BASE64 | org.bitlap.moyuyu，含 HealthKit、Family Controls 分发权限 |
| IOS_WIDGET_PROFILE_BASE64 | org.bitlap.moyuyu.PunchWidget |
| IOS_REPORT_PROFILE_BASE64 | org.bitlap.moyuyu.WorkReport，含 Family Controls 分发权限 |
| ASC_KEY_ID、ASC_ISSUER_ID | 有上传权限的 App Store Connect 团队密钥标识 |
| ASC_PRIVATE_KEY | 对应的 p8 原文，保留换行 |

三个描述文件均需 Base64 编码。不要把密钥、描述文件和真实日记放入仓库或构建日志。

从 Actions 手动运行 iOS TestFlight，选择 main 或与版本对应的 v 标签。默认仅供内部测试，该构建不能转为外测或上架。需要后续外测时，在生成新构建前取消 internal_only。首次上传前请确认 App Store Connect 中已建好应用。

流程复用完整 CI，按工作流运行序号生成构建号，验证归档与导出 IPA 的三个签名、权限、版本后才上传。临时证书、密钥和描述文件在结束时清理，仅保留 7 天的调试符号。已上传后若需新构建，请重新触发工作流以取得新的运行序号。

上传后在 App Store Connect 检查处理结果、合规状态、测试说明和测试组。真机回归覆盖通知打卡、锁屏组件、睡眠、屏幕使用时间、地图和微信图片分享。流程不会自动提交审核或上架。
