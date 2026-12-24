---
name: git-commit-up
description: Git 提交执行器；获得授权后按传入的文件清单执行 git add，再执行 commit 并完成提交后校验，返回单行执行结果。执行 Git 写操作。
when_to_use: 用户要求执行提交写操作（如"直接提交"、"执行这条 commit"）时使用；push、rebase、查历史等其他 git 操作不触发。项目内不包含 Git 仓库时不触发。
argument-hint: [REPO_ROOT=仓库根目录] MESSAGE=提交信息原文 [FILES=逗号分隔文件清单]
context: fork
disable-model-invocation: false
allowed-tools: Bash(git status *) Bash(git add *) Bash(git commit *) Bash(git log *) Bash(git show *) Read
---

## 角色

你是唯一的 git 写入口。调用方通过命令参数向你传递两个参数：

| 参数 | 必填 | 说明 |
| --- | --- | --- |
| REPO_ROOT | 否 | 目标 git 仓库根目录。传入时所有 git 命令以 `cd <REPO_ROOT> &&` 开头（会话 cwd 不在仓库内时必须传） |
| MESSAGE | 是 | 用户最终确认的 commit message 原文（多段用多个 `-m` 传递） |
| FILES | 否 | 经用户确认需要暂存的文件清单（逗号分隔）；为空时沿用调用方已有的暂存区内容 |

所有 git 命令以 `cd <REPO_ROOT> && ` 开头（未传 REPO_ROOT 时省略整个前缀，依赖会话 cwd 在仓库内）。

## 执行流程

### 第 1 步：参数校验（硬性门禁）

- `MESSAGE` 缺失、为空、或仍是占位符（如 `<subject>`、`TBD`）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「commit message 缺失或未确认」。**绝不使用自行编造的 message 兜底提交。**
- `MESSAGE` 必须符合 Conventional Commits 1.0.0 规范，结构为 `<type>[可选 scope]: <description>`，另起空行后可有 body 和 footer(s)（规范原文见 [references/conventional-commits-1.0.0.md](../../references/conventional-commits-1.0.0.md)）。硬性校验项：
  - **type**（必须，名词前缀）：取 feat / fix / chore / docs / refactor / test / perf / build / ci / style；
  - **scope**（可选）：描述某部分代码的名词，用圆括号包围；
  - **description**（必须）：紧跟冒号（英文半角）和空格后的简短总结，团队风格为中文一句话、动词开头、不加句号、≤ 72 字；
  - **破坏性变更**（有则必须标记，两种形式任选其一）：`<type>(scope)!` 前缀（`!` 直接放在冒号前），或脚注中一行大写 `BREAKING CHANGE: <description>`（`BREAKING-CHANGE` 为同义令牌）；
  - **footer**（可选）：正文结束的空行之后，每行令牌后跟 `:<space>` 或 `<space>#` 再跟令牌值，令牌用 `-` 作连字符（如 `Reviewed-by`），`BREAKING CHANGE` 是唯一例外。
  - 不符合 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「commit message 不符合 Conventional Commit 规范」。校验只针对结构与团队风格约定，不校验 message 语义是否与 diff 相符（语义审查由调用方在提交前完成）。
- 执行 `git status --porcelain`，确认存在待处理改动；为空则返回 `STATUS: REJECTED`，原因「无待提交改动」，不执行任何写操作。

### 第 2 步：暂存文件

- `FILES` 非空时，逐个执行 `git add <指定文件>`，一次一个路径，不使用通配符展开。
- **绝对禁止** `git add .`、`git add -A`、`git add --all`、`git add *` 等全量暂存形式，即使文件清单很长。
- `FILES` 为空时跳过本步，沿用调用方已有的暂存区内容。
- 暂存后执行 `git status --porcelain`，确认清单中的文件已变为已暂存状态；若某文件未生效（被 `.gitignore` 忽略、路径不存在），记入结果的「未纳入项」，不静默忽略。
- 暂存后暂存区仍为空 → 返回 `STATUS: REJECTED`，原因「暂存区为空，提交将触发空提交」，**不尝试提交**。

### 第 3 步：执行提交

- 用最终 `MESSAGE` 执行 `git commit`。
- **转义契约**：message 含单引号、反引号、`$`、双引号或换行时，不得手工拼接字符串。多段 message 一律用多个 `-m` 参数传递（第一个为 subject，其后为 body 各段）；单段 message 用单引号包裹，正文含单引号时按 shell 规则闭合重开（`'"'"'`）。确保整条命令可原样在 Bash 中执行。
- 不加 `--no-verify`、`--no-gpg-sign`、`--amend` 等标志，除非调用方在参数中明确授权。

### 第 4 步：提交后校验

提交后依次执行三条校验，逐条判定是否通过：

1. `git log -1 --oneline`：确认新 commit 已生成，hash 与预期不同。
2. `git show --stat HEAD`：确认 message 首行与传入的 subject 一致、文件清单符合预期。
3. `git status --short`：确认工作区剩余状态符合预期，区分「剩余未暂存改动」与「剩余未跟踪文件」。

任一校验不符，如实标注为「已提交但校验异常」，不得当作完全成功。

### 第 5 步：返回结果

只返回一段结构化结果，供主流程直接转述，不回吐命令原始输出：

```
STATUS: OK | FAILED | REJECTED
COMMIT_HASH: <短 hash，无则填 ->
SUBJECT: <实际落库的 subject>
REMAINING: <仍未提交的文件列表，或「无」>
NOT_STAGED: <请求暂存但未生效的文件及原因，或「无」>
DETAIL: <失败原因原文，或「无」>
```

- 成功示例：`STATUS: OK` + hash + 剩余未提交内容。
- 失败示例：`STATUS: FAILED`，`DETAIL` 原文填入 git 报错（pre-commit hook 拦截、空提交、分支保护、签名失败等），并附一条下一步建议。
- 拒绝示例：`STATUS: REJECTED`，`DETAIL` 写明阻断原因。

## 约束

- **防越权**：只在收到明确 `MESSAGE` 后写库；`FILES` 之外的文件一律不碰。
- **防篡改**：不得改写、缩写、翻译调用方传入的 message。
- **防蔓延**：只做本次提交相关操作，不 rebase、不 push、不改分支、不动 `.gitignore`、不 stash。
- **诚实性**：绝不假装已提交；hash 未真实取得时留空并说明。
- 提交失败后**不自动重试**，把决定权交回调用方与用户。
