# Conventional Commits 1.0.0 示例

术语与规范原文一致：提交说明由 `<类型>[可选 范围]: <描述>`、`[可选 正文]`、`[可选 脚注]` 组成。`fix` 对应 SemVer 的 PATCH，`feat` 对应 MINOR，带破坏性变更的提交对应 MAJOR。

## feat：新增功能

包含描述，并且脚注中有破坏性变更：

```text
feat: allow provided config object to extend other configs

BREAKING CHANGE: `extends` key in config file is now used for extending other config files
```

包含范围：

```text
feat(lang): add polish language
```

包含范围的中文示例：

```text
feat(user): 新增用户头像上传接口

支持 JPEG、PNG、WebP 格式，单张图片不超过 5MB。图片统一缩放至 256x256 后存入 S3。
```

## fix：修复 bug

包含多行正文和多行脚注：

```text
fix: prevent racing of requests

Introduce a request id and a reference to latest request. Dismiss
incoming responses other than from latest request.

Remove timeouts which were used to mitigate the racing issue but are
obsolete now.

Reviewed-by: Z
Refs: #123
```

包含范围的中文示例：

```text
fix(order): 修正国际订单的超时时间计算

计算订单过期时间时未应用时区偏移，导致 UTC+8 及以上时区的用户订单被提前关闭。
```

## 破坏性变更：两种标记形式

用 `!` 提醒注意破坏性变更（`!` 直接放在冒号前）：

```text
feat!: send an email to the customer when a product is shipped
```

包含范围和破坏性变更 `!`：

```text
feat(api)!: send an email to the customer when a product is shipped
```

包含 `!` 和 BREAKING CHANGE 脚注（用了 `!`，脚注可写可不写；描述中应说明破坏性变更）：

```text
feat!: drop support for Node 6

BREAKING CHANGE: use JavaScript features not available in Node 6.
```

破坏性变更可以是任意类型提交的一部分。脚注令牌必须用 `-` 作连字符（如 `Reviewed-by`），`BREAKING CHANGE` 是唯一例外。

## chore：构建、工具链维护

```text
chore(deps): 将 spring-boot 从 3.1.4 升级到 3.2.0
```

## refactor：重构

```text
refactor(payment): 抽取支付网关抽象层

将 PaymentService 拆分为 PaymentGateway 接口与各自的具体实现（StripeGateway、WechatGateway）。运行行为无变化。
```

## 其他类型

`build`、`ci`、`docs`、`style`、`test`、`perf` 等类型同样合法，除 `fix` 和 `feat` 外在语义化版本中没有隐式影响（除非包含破坏性变更）：

```text
build: bump eslint to 8.0.0
ci: switch from Travis to GitHub Actions
docs: correct spelling of CHANGELOG
style: adjust indentation and blank lines
test: add regression case for order timeout
perf: reduce memory usage of image cache
```

不包含正文的提交说明（`docs: correct spelling of CHANGELOG`）同样符合规范。

## 反面示例（供参考，避免这样写）

- 错误：`fix bug` —— 没有说明修的是什么 bug
- 错误：`update code` —— 没有说明改了什么代码
- 错误：`WIP` —— 提交了半成品
- 错误：`feat: Add new feature for user authentication with JWT tokens and session management including refresh token support` —— 超过 72 字（团队风格约定：description 用中文、动词开头、结尾不加句号、不超过 72 字）
- 错误：破坏性变更未标记 —— 规范要求破坏性变更必须标记，要么在 `<类型>(范围)` 前缀加 `!`，要么作为脚注中的 `BREAKING CHANGE:` 一项
