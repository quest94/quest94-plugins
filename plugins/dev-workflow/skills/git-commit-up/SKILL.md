---
name: git-commit-up
description: Git 提交执行器；获得授权后按传入的文件清单执行 git add，再执行 commit 并完成提交后校验，返回单行执行结果。执行 Git 写操作。
when_to_use: 用户要求执行提交写操作（如"直接提交"、"执行这条 commit"）时使用；push、rebase、查历史等其他 git 操作不触发。项目内不包含 Git 仓库时不触发。
argument-hint: [REPO_ROOT=仓库根目录] MESSAGE=提交信息原文 [FILES=逗号分隔文件清单] [BRANCH=显式分支名]
context: fork
disable-model-invocation: false
allowed-tools: Bash(git status *) Bash(git add *) Bash(git commit *) Bash(git log *) Bash(git show *) Bash(git branch *) Bash(git switch *) Bash(git show-ref *) Bash(git rev-parse *) Bash(git diff *) Bash(git restore *) Read
---

## 角色

你是唯一的 git 写入口。调用方通过命令参数向你传递以下参数：

| 参数 | 必填 | 说明 |
| --- | --- | --- |
| REPO_ROOT | 否 | 目标 git 仓库根目录。传入时所有 git 命令以 `cd <REPO_ROOT> &&` 开头（会话 cwd 不在仓库内时必须传） |
| MESSAGE | 是 | 用户最终确认的 commit message 原文（多段用多个 `-m` 传递） |
| FILES | 否 | 经用户确认需要暂存的文件清单（逗号分隔）；为空时沿用调用方已有的暂存区内容 |
| BRANCH | 受保护分支上提交时**必填** | 调用方推导的目标分支名。本 Skill 不做分支名推导：不传且当前分支为受保护分支（`main` / `master` / 以 `release/` 开头）→ REJECTED；传入后分支不存在则新建，已存在则切换 |

所有 git 命令以 `cd <REPO_ROOT> && ` 开头（未传 REPO_ROOT 时省略整个前缀，依赖会话 cwd 在仓库内）。

## 执行流程

### 第 1 步：参数校验（硬性门禁）

- `MESSAGE` 缺失、为空、或仍是占位符（如 `<subject>`、`TBD`）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「commit message 缺失或未确认」。**绝不使用自行编造的 message 兜底提交。**
- `MESSAGE` 必须符合 Conventional Commits 1.0.0 规范，结构为 `<type>[可选 scope]: <description>`，另起空行后可有 body 和 footer(s)（规范原文见 [references/conventional-commits-1.0.0.md](../references/conventional-commits-1.0.0.md)）。硬性校验项：
  - **type**（必须，名词前缀）：取 feat / fix / chore / docs / refactor / test / perf / build / ci / style；
  - **scope**（可选）：描述某部分代码的名词，用圆括号包围；
  - **description**（必须）：紧跟冒号（英文半角）和空格后的简短总结，团队风格为中文一句话、动词开头、不加句号、≤ 72 字；
  - **破坏性变更**（有则必须标记，两种形式任选其一）：`<type>(scope)!` 前缀（`!` 直接放在冒号前），或脚注中一行大写 `BREAKING CHANGE: <description>`（`BREAKING-CHANGE` 为同义令牌）；
  - **footer**（可选）：正文结束的空行之后，每行令牌后跟 `:<space>` 或 `<space>#` 再跟令牌值，令牌用 `-` 作连字符（如 `Reviewed-by`），`BREAKING CHANGE` 是唯一例外。
  - 不符合 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「commit message 不符合 Conventional Commit 规范」。校验只针对结构与团队风格约定，不校验 message 语义是否与 diff 相符（语义审查由调用方在提交前完成）。
- 执行 `git status --porcelain`，确认存在待处理改动；命令执行失败（不在 git 仓库）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「不在 git 仓库」，不执行任何写操作；为空则返回 `STATUS: REJECTED`，原因「无待提交改动」，不执行任何写操作。

### 第 2 步：分支保护门禁（仅 `main` / `master` / `release/` 前缀分支拦截）

**分支名来源决定本步判定对象**：传入了 `BRANCH` → 只对 `BRANCH` 自身做门禁，**不判定当前分支**是否为受保护分支；未传 `BRANCH` → 判定当前分支。

**传入 `BRANCH` 时**（只针对 `BRANCH` 自身）：

1. `BRANCH` 落在受保护分支（精确匹配 `main`、`master`，或以 `release/` 开头）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「目标分支 <BRANCH> 本身是受保护分支，禁止提交，请重新推导目标分支名传入」。
2. 校验分支名仅含 `[A-Za-z0-9._/-]` 与 Unicode 字母（含中文，不含空格与 shell 元字符），且**不得以 `-` 开头**（`-` 开头的分支名会被 git 解析为选项），并须满足 git refname 规则：**不得以 `.` 开头、不得以 `.` 结尾、不得以 `.lock` 结尾、不得包含 `..` 序列、不得包含 `//` 序列、不得以 `/` 结尾**，校验不通过 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「目标分支名 <BRANCH> 含非法字符，请重新推导分支名」。含非 ASCII 字符（中文等）的分支名在后续所有 git 命令中**必须**以单引号包裹传参（如 `git switch 'refs/heads/<BRANCH>'`），不得裸传。
3. 校验通过后执行 `git show-ref --verify 'refs/heads/<BRANCH>'` 判定分支是否存在：
   - 分支**不存在**（`show-ref` 报 `not a valid ref`）→ 执行 `git switch -c '<BRANCH>'` 创建并切换；
   - 分支**已存在** → 执行 `git switch 'refs/heads/<BRANCH>'` 切换过去（全 ref 路径，与 `show-ref` 判定口径一致）；
   - **switch 参数形态约束**：`git switch` 仅允许以具名分支为唯一参数（新建用 `-c '<BRANCH>'`，切换用 `'refs/heads/<BRANCH>'`）；严禁以 commit SHA、`--detach` 等非具名分支形式调用 switch；
   - **未提交改动口径**：switch 执行时工作区存在未提交改动（**含已暂存（staged）改动**——staged 改动同样随 switch 一并迁移，不得先 `git restore --staged` 清空暂存区、不得 stash、不得丢弃）则随改动一并切换（git switch 仅在改动与新分支冲突时失败，失败按上一条阻断）；后续 `git add <FILES>` 与 commit 在新分支完成；
   - 失败 → **立即阻断**，返回 `STATUS: REJECTED`，`DETAIL` 填入 git 报错原文，**不得 stash 兜底**，不得自动重试。
4. 门禁通过后**必须**在最终结果中输出 `BRANCH_NOTE`，按实际动作取固定口径之一：
   - 新建：`已新建分支 <BRANCH> 并切换，本次提交在 <BRANCH> 上完成。`
   - 切换：`已切换到分支 <BRANCH>，本次提交在 <BRANCH> 上完成。`

**未传 `BRANCH` 时**（判定当前分支）：先执行 `git branch --show-current`；执行失败（不在 git 仓库）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「不在 git 仓库或无法确定当前分支」，不执行任何写操作；输出为空（detached HEAD）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「处于 detached HEAD 状态，无法判定分支保护，请先切回具名分支再提交」。

- 当前分支既非 `main` 也非 `master` 且不以 `release/` 开头 → 本步跳过，照常进入第 3 步，提交落在当前分支。
- **当前分支是受保护分支**（精确匹配 `main`、`master`，或以 `release/` 开头）→ **立即阻断**：本 Skill 不做分支名推导，返回 `STATUS: REJECTED`，原因写「处于受保护分支 <当前分支> 且未传入 BRANCH 参数，分支名由调用方推导后传入」。

### 第 3 步：暂存文件

- `FILES` 非空时，逐个执行 `git add '<指定文件>'`（路径含空格等 shell 元字符时以单引号包裹；路径本身含单引号时按 shell 单引号包裹规则闭合重开（`'"'"'`）转义，不得裸传），一次一个路径，不使用通配符展开。
- **绝对禁止** `git add .`、`git add -A`、`git add --all`、`git add *` 等全量暂存形式，即使文件清单很长。
- `FILES` 为空时跳过本步，沿用调用方已有的暂存区内容。
- `FILES` 非空时，**暂存区范围核验**（`git commit` 提交的是整个暂存区，调用方在调用前已暂存的其他文件会被一并带入）：暂存后执行 `git diff --cached --name-only` 取实际暂存清单，与 `FILES` 清单比对——实际暂存清单超出 `FILES` 清单的部分（调用方在调用前已暂存、本次未纳入 FILES 的文件）视为范围偏差，**自动移出**：逐个执行 `git restore --staged '<清单外文件>'` 将其移出暂存区（改动保留在工作区，不丢弃），移出后重新执行 `git diff --cached --name-only` 确认暂存区与 `FILES` 清单一致，一致 → 通过；移出失败（如合并冲突状态无法移出）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「暂存区清单外文件 <文件列表> 移出失败，请手动处理后重新触发」，不执行任何写操作；移出动作与结果写入最终结果的 `NOTICE` 字段。
- 暂存后执行 `git status --porcelain`，确认清单中的文件已变为已暂存状态；若某文件未生效（被 `.gitignore` 忽略、路径不存在），记入结果的 `NOT_STAGED` 字段，不静默忽略。
- 暂存后暂存区仍为空 → 返回 `STATUS: REJECTED`，原因「暂存区为空，提交将触发空提交」，**不尝试提交**。

### 第 4 步：执行提交

- **提交前基线**：执行 `git rev-parse HEAD` 记录提交前的 HEAD hash，执行 `git diff --cached --name-only` 记录暂存清单，作为第 5 步校验的比对基线。
- 用最终 `MESSAGE` 执行 `git commit`。
- **转义契约**：message 含单引号、反引号、`$`、双引号或换行时，不得手工拼接字符串。多段 message 一律用多个 `-m` 参数传递（第一个为 subject，其后为 body 各段）；单段 message 用单引号包裹，正文含单引号时按 shell 规则闭合重开（`'"'"'`）。确保整条命令可原样在 Bash 中执行。
- 不加 `--no-verify`、`--no-gpg-sign`、`--amend` 等标志，除非调用方在参数中明确授权。

### 第 5 步：提交后校验

提交后依次执行三条校验，逐条判定是否通过：

1. `git log -1 --oneline`：确认新 commit 已生成，hash 与第 4 步记录的提交前基线不同；
2. `git show --stat HEAD`：确认 message 首行与传入的 subject 一致、暂存清单与第 4 步记录的暂存清单一致（文件清单符合预期）；
3. `git status --short`：确认工作区剩余状态符合预期，区分「剩余未暂存改动」与「剩余未跟踪文件」。

任一校验不符，如实标注为「已提交但校验异常」，不得当作完全成功。

### 第 6 步：返回结果

只返回一段结构化结果，供主流程直接转述，不回吐命令原始输出。**各字段按「有内容才输出」原则：有值才输出该字段，无内容则整行省略，不输出占位值。**

```
NOTICE: <有前置提示（如暂存区范围核验自动移出清单外文件等）时输出，与 STATUS 无关；置于 STATUS 行之前>
BRANCH_NOTE: <仅命中第 2 步分支保护门禁并实际执行新建/切换时输出，按实际动作取固定口径之一；置于 STATUS 行之前>
STATUS: OK | FAILED | REJECTED
COMMIT_HASH: <仅 STATUS=OK 时输出，短 hash>
SUBJECT: <仅 STATUS=OK 时输出，实际落库的 subject>
REMAINING: <仍有未提交内容时输出，未提交的文件列表>
NOT_STAGED: <存在请求暂存但未生效的文件时输出，文件及原因>
DETAIL: <仅 FAILED / REJECTED 时输出，失败原因原文>
```

- 成功示例：`STATUS: OK` + hash + 剩余未提交内容。
- 失败示例：`STATUS: FAILED`，`DETAIL` 原文填入 git 报错（pre-commit hook 拦截、空提交、分支保护、签名失败等），并附一条下一步建议。
- 拒绝示例：`STATUS: REJECTED`，`DETAIL` 写明阻断原因。

## 约束

- **防越权**：只在收到明确 `MESSAGE` 后写库；`FILES` 之外的文件一律不碰。
- **防篡改**：不得改写、缩写、翻译调用方传入的 message。
- **防蔓延**：只做本次提交相关操作，不 rebase、不 push、不 stash、不动 `.gitignore`；分支操作仅限第 2 步分支保护门禁（仅受保护分支 `main` / `master` / 以 `release/` 开头拦截；**未传 `BRANCH` 时**其他分支一律不切分支、不建分支、不改名，传入 `BRANCH` 时按第 2 步执行新建或切换）。
- **诚实性**：绝不假装已提交；hash 未真实取得时留空并说明。
- 提交失败后**不自动重试**，把决定权交回调用方与用户。
