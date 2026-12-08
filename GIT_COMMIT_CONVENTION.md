# Git提交规范

本项目遵循统一的提交信息规范，便于版本管理和变更追踪。

## 提交信息格式

```
[TYPE](VERSION):描述

[TYPE][TASK_ID](VERSION):描述（高级格式，包含任务号）
```

## 类型（TYPE）

| 类型 | 说明 | 示例 |
|------|------|------|
| **BugFix** | 修复bug | `[BugFix](v6.1.5):修复iOS打包失败` |
| **Feature** | 新功能 | `[Feature](v6.1.5):接入视频播放库` |
| **Other** | 其他改动（UI调整、代码清理等） | `[Other]:UI调整` |
| **Chore** | 工程化改动（配置、gitignore等） | `Chore: Ignore iOS build artifacts` |

## 版本号（VERSION）

- 格式：`v6.1.5` 或 `6.1.5`
- **可选**：某些提交（如Other、Chore）可以不带版本号
- 版本号应与 `pubspec.yaml` 中的版本保持一致

## 任务号（TASK_ID）

- 格式：`[任务号]` 或 `[BugFix][任务号]`
- **可选**：当提交关联Jira/禅道等任务管理系统的任务时使用
- 示例：`[BugFix][8232](v6.1.5):解决CGM连接问题`

## 描述（描述）

- **使用中文**描述变更内容
- **简洁明了**：一行话说清楚改了什么
- **避免过长**：超过60个字符需要换行到body

## 提交示例

**基础格式**（最常用）：
```bash
git commit -m "[BugFix](v6.1.5):修复iOS打包失败"
git commit -m "[Feature](v6.1.5):接入视频播放库"
git commit -m "[Other]:UI调整"
git commit -m "Chore: Ignore iOS build artifacts"
```

**高级格式**（包含任务号和详细说明）：
```bash
git commit -m "[BugFix][8232](v6.1.5):解决CGM连接问题

修复iOS设备在弱网环境下无法连接CGM的问题。
原因：超时时间设置过短，改为3s后解决。

Fixes #8232"
```

## 提交建议

- ✅ 每次提交只做**一件事**（修复一个bug或添加一个功能）
- ✅ 频繁提交，便于回滚
- ✅ 提交信息**清晰准确**
- ❌ 避免一个提交混合多个改动
- ❌ 避免使用通用词如"update"、"fix"、"refactor"而不说明具体内容

## 查看历史

查看项目的提交历史，了解规范的实际应用：
```bash
git log --oneline -20
```
