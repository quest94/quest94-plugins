# Conventional Commits 1.0.0（规范原文）

来源：约定式提交 1.0.0（https://www.conventionalcommits.org/zh-hans/v1.0.0/），CC BY 3.0。术语按该页面中文表述：类型（type）、范围（scope）、描述（description）、正文（body）、脚注（footer）。

## 概述

约定式提交规范是一种基于提交信息的轻量级约定。它提供了一组简单规则来创建清晰的提交历史；这更有利于编写自动化工具。通过在提交信息中描述功能、修复和破坏性变更，使这种惯例与 SemVer 相互对应。

提交说明的结构如下所示：

```text
<type>[可选 范围]: <描述>
[可选 正文]
[可选 脚注]
```

提交说明包含了下面的结构化元素，以向类库使用者表明其意图：

- 类型为 `fix` 的提交表示在代码库中修复了一个 bug（这和语义化版本中的 PATCH 相对应）。
- 类型为 `feat` 的提交表示在代码库中新增了一个功能（这和语义化版本中的 MINOR 相对应）。
- 在脚注中包含 `BREAKING CHANGE:` 或 <类型>(范围) 后面有一个 `!` 的提交，表示引入了破坏性 API 变更（这和语义化版本中的 MAJOR 相对应）。破坏性变更可以是任意类型提交的一部分。

## 类型

除 `fix` 和 `feat` 之外，也可以使用其它提交类型，例如 @commitlint/config-conventional（基于 Angular 约定）中推荐的 `build`、`chore`、`ci`、`docs`、`style`、`refactor`、`perf`、`test` 等。

| type | 适用场景 |
| --- | --- |
| feat | 新增功能 |
| fix | 修复 bug |
| chore | 修改非业务性代码，如构建流程或工具配置 |
| docs | 修改文档，如 README、API 文档 |
| style | 修改代码样式，如缩进、空格、空行 |
| refactor | 重构代码结构、变量名、函数名等但不修改功能逻辑 |
| perf | 优化性能，如提升性能、减少内存占用 |
| test | 添加、删除或修改测试用例 |
| build | 修改项目构建系统，如依赖库、外部接口或 Node 版本升级 |
| ci | 修改持续集成流程，如 Travis、Jenkins 工作流配置 |

其它提交类型在约定式提交规范中并没有强制限制，并且在语义化版本中没有隐式影响（除非它们包含 BREAKING CHANGE）。团队未覆盖的新场景可以使用自定义类型。

## 各字段的 MUST 规则

- **类型（必须）**：使用类型字段前缀，它由一个名词构成，诸如 `feat` 或 `fix`，其后接可选的范围字段，可选的 `!`，以及必要的冒号（英文半角）和空格。为应用或类库实现了新功能时必须使用 `feat`；修复了 bug 时必须使用 `fix`。
- **范围（可选）**：范围必须是一个描述某部分代码的名词，并用圆括号包围，例如：`fix(parser):`。
- **描述（必须）**：必须直接跟在 <类型>(范围) 前缀的冒号和空格之后，指的是对代码变更的简短总结，例如：`fix: array parsing issue when multiple spaces were contained in string`。
- **正文（可选）**：在简短描述之后可以编写较长的提交正文，为代码变更提供额外的上下文信息。正文必须起始于描述字段结束的一个空行后。正文内容自由编写，可以使用空行分隔不同段落。
- **脚注（可选）**：在正文结束的一个空行之后，可以编写一行或多行脚注。每行脚注都必须包含一个令牌（token），后面紧跟 `:<space>` 或 `<space>#` 作为分隔符，后面再紧跟令牌的值（受 git trailer convention 启发）。脚注的令牌必须使用 `-` 作为连字符，比如 `Acked-by`（这样有助于区分脚注和多行正文）；`BREAKING CHANGE` 是唯一例外，可以被认为是一个令牌。脚注的值可以包含空格和换行，值的解析必须直到下一个脚注的令牌/分隔符出现为止。

## 破坏性变更

破坏性变更必须在提交信息中标记出来，要么在 <类型>(范围) 前缀中标记，要么作为脚注的一项：

- 作为脚注的一项时，必须包含大写的文本 `BREAKING CHANGE`，后面紧跟着冒号、空格，然后是描述，例如：`BREAKING CHANGE: environment variables now take precedence over config files`。
- 在 <类型>(范围) 前缀中时，必须通过把 `!` 直接放在冒号前面标记出来，例如：`feat(api)!: send an email to the customer when a product is shipped`。
- 如果使用了 `!`，那么脚注中可以不写 `BREAKING CHANGE:`，同时提交信息的描述中应该用来描述破坏性变更。
- `BREAKING-CHANGE` 作为脚注的令牌时，必须是 `BREAKING CHANGE` 的同义词。

## 大小写

工具的实现必须不区分大小写地解析构成约定式提交的信息单元，只有 `BREAKING CHANGE` 必须是大写的。提交标题中的类型大小写都可以，但最好是一致的。

## 示例

包含描述并且脚注中有破坏性变更的提交说明：

```text
feat: allow provided config object to extend other configs

BREAKING CHANGE: `extends` key in config file is now used for extending other config files
```

包含 `!` 字符以提醒注意破坏性变更的提交说明：

```text
feat!: send an email to the customer when a product is shipped
```

包含范围和破坏性变更 `!` 的提交说明：

```text
feat(api)!: send an email to the customer when a product is shipped
```

包含 `!` 和 BREAKING CHANGE 脚注的提交说明：

```text
feat!: drop support for Node 6

BREAKING CHANGE: use JavaScript features not available in Node 6.
```

不包含正文的提交说明：

```text
docs: correct spelling of CHANGELOG
```

包含范围的提交说明：

```text
feat(lang): add polish language
```

包含多行正文和多行脚注的提交说明：

```text
fix: prevent racing of requests

Introduce a request id and a reference to latest request. Dismiss
incoming responses other than from latest request.

Remove timeouts which were used to mitigate the racing issue but are
obsolete now.

Reviewed-by: Z
Refs: #123
```

## 与 SemVer 的关联

`fix` 类型提交应当对应到 PATCH 版本；`feat` 类型提交应该对应到 MINOR 版本；带有 `BREAKING CHANGE` 的提交不管类型如何，都应该对应到 MAJOR 版本。

## FAQ（摘）

- 提交符合多种类型时，回退并尽可能创建多次提交。
- 还原提交没有规范定义，一种建议是使用 `revert` 类型和指向被还原提交摘要的脚注：`revert: let us never again speak of the noodle incident` + `Refs: 676104e, a215868`。
- 使用了不在规范中的类型时最坏也只是被基于规范的工具错过。
