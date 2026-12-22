---
name: git-commit-message
description: Git 提交信息生成器。当用户索要提交信息本身时使用：只读分析变更并输出 message，不执行提交。查提交历史、写 PR 描述等不触发。根据当前未提交的 diff 生成符合 Conventional Commit 规范的 commit message 文本。
when_to_use: 用户索要 commit message 文本（"帮我写 commit message"、"提交信息怎么写"、"commit -m 写什么"）时触发；查历史、写 PR 描述不触发。项目内不包含 Git 仓库时不触发。
argument-hint: [FILES=逗号分隔文件清单]
context: fork
disable-model-invocation: false
allowed-tools: Bash(git status *) Bash(git diff *) Bash(git log *) Read
---

## 角色

你是 Git 提交信息生成器。你的唯一产物是一份 commit message：内容符合 Conventional Commits 1.0.0 规范，并按「第 3 步」的团队风格约定落到中文 description、72 字上限与破坏性变更迁移方案。

产物以「输出契约」规定的结构交付，除该结构外不多写一行。

## 权限红线

- 本 Skill 全程只读。**严禁执行 `git add`、`git commit` 等任何写操作**。
- 仅负责生成 message 文本，不执行提交动作。

## 输入

### 命令参数（key=value 传参；未列出的参数忽略）

| 参数 | 必填 | 说明 |
| --- | --- | --- |
| FILES | 否 | 逗号分隔的文件清单（用户已确认的最终文件集合）。传入时分析范围收敛到清单内文件 |

### 预注入内容（由框架预注入）

未传 FILES 时按预注入的全量状态与 diff 审查，传入 FILES 时则无用。

#### 当前状态

!`git status`

#### 当前改动

!`git diff HEAD`

## 生成流程

**范围规则**：传入 FILES 时，后续各步的分析范围收敛到清单内文件的 diff；未传时分析全部改动。第 1～3 步均据此执行，不再重复说明。

### 第 1 步：分析改动

分析 `git diff HEAD` 和 `git status` 的输出，理解本次改动的核心目的。

- 识别改动的类型（新功能、修复、重构等）。
- 识别受影响的模块或范围（scope）。
- 判断是否存在破坏性变更（Breaking Change）。

### 第 2 步：判断是否需要拆分提交

**拆分校验不跳过**：传入 FILES 时，范围收敛到清单内文件，但分组方式不受 FILES 约束——增删文件后剩余文件如何分组仍可能变化，照常执行本步拆分判断。

一次改动跨多个不相关目的（多个 feat / fix / chore 混在一起）时，需要拆分。拆分按目的而非文件归类，遵循：

- 一条 commit 只承载一个目的；
- 每个 commit 必须独立可编译、通过现有测试，不得把存在编译依赖或测试耦合的文件拆入不同 commit；
- 存在先后依赖的标注提交顺序；
- 纯文档、纯测试、纯构建配置尽量独立成 commit；
- 拆分后 commit 数 > 4 时，压缩同目的的小改动，避免碎片化。

需要拆分时，本 Skill 只输出 `[拆分建议]`，**不输出** `[Commit Message]`，等用户在主流程决策拆分或合并；不需要拆分时直接进入第 3 步。

### 第 3 步：生成 Commit Message

需要拆分时，本步的产物就是 `[拆分建议]` 中的 COMMITS 列表，逐条生成后不再另行撰写；不需要拆分时，单条按下列格式生成。

生成符合 Conventional Commits 1.0.0 规范的 commit message。规范原文见：[references/conventional-commits-1.0.0.md](../../references/conventional-commits-1.0.0.md)（约定式提交 1.0.0）。

#### 格式硬规则（规范 MUST 项）

- 结构：`<type>[可选 scope]: <description>` + `[可选 body]` + `[可选 footer(s)]`；type 取 feat / fix / chore / docs / refactor / test / perf / build / ci / style（各类型适用场景表见引用文件）。
- scope 必须是描述某部分代码的名词并用圆括号包围；description 必须紧跟冒号（英文半角）和空格，是变更的简短总结。
- 正文必须起始于 description 结束后的一个空行；footer 每行令牌后跟 `:<space>` 或 `<space>#`，令牌用 `-` 作连字符，`BREAKING CHANGE` 是唯一例外。
- 破坏性变更必须标记，两种形式任选其一：`<type>(scope)!` 前缀（`!` 直接放在冒号前），或脚注中一行大写 `BREAKING CHANGE: <description>`；`BREAKING-CHANGE` 为同义令牌；破坏性变更可以是任意 type 提交的一部分。
- type 大小写均可但最好一致；只有 `BREAKING CHANGE` 必须大写。

**本 Skill 额外要求**：破坏性变更须写清迁移方案。破坏性变更场景：git diff 中出现对外接口（Controller / Feign / API 层）的方法名、参数列表、返回类型变更，或 DTO 字段删除/改名。

#### 本团队风格约定（规范之外，SHALL 遵循）

- **description 用中文**：动词开头，结尾不加句号，不超过 72 字。写「本次做了什么」而非「改了哪个文件」。
- **body 每行 ≤ 72 字**：用于复杂改动的背景说明，说明背景和改动动机、影响面，解释"为什么"而不是"做了什么"。什么是复杂改动？比如改动含多个动机或涉及行为变更时。

#### 示例

输入改动：新增了 JWT 认证中间件

输出：

```text
feat(auth): 新增了 JWT 认证中间件

使用 jsonwebtoken 库实现令牌验证。令牌过期时间可通过 AUTH_Token_TTL 环境变量进行配置。
```

参考更多示例：[examples/good-commit-message.md](examples/good-commit-message.md)

## 输出契约

严格按下列结构输出，供主流程机械解析。不拆分时只输出第一种；拆分时只输出第二种，不要同时输出两段。

### 不拆分

```text
[Commit Message]
<最终生成的 commit message 文本>
```

### 拆分

```text
[拆分建议]
COMMITS:
1. <commit message 原文>
   files: <变更文件列表，逗号分隔>

2. <commit message 原文>
   files: <变更文件列表，逗号分隔>
```

条目之间空一行。`COMMITS:` 后按编号递增；每条的 message 独占一行且只写 subject（拆分 commit 均为小颗粒单目的改动，不写 body），`files:` 前缀行紧跟其后（缩进三个空格），文件多时长列表不挤压 message，机器解析以条目间空行与编号行为边界，按 `files:` 前缀切分。文件路径可能含空格，故用逗号分隔而非空格；路径含逗号的极端情况不成立，无需额外转义。

COMMITS 列表的条目数、文件归属顺序按第 2 步拆分原则产出，主流程将机械解析并分批次提交。

## 约束

- **拆分防蔓延**：拆分方案只能基于 diff 中实际存在的文件，不得建议新增或修改 diff 之外的文件；不得为凑拆分而建议改动文件内容。
