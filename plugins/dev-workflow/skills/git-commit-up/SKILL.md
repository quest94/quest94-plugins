---
name: git-commit-up
description: Git 提交执行器；获得授权后按传入的文件清单执行 git add，再执行 commit 并完成提交后校验，返回结构化执行结果。执行 Git 写操作。
when_to_use: 用户要求执行提交写操作（如"直接提交"、"执行这条 commit"）时使用；push、rebase、查历史等其他 git 操作不触发。项目内不包含 Git 仓库时不触发。
argument-hint: [REPO_ROOT=仓库根目录] MESSAGE=提交信息原文 [BASE_HEAD=diff 基准锚点] [FILES=逗号分隔文件清单] [HUNKS=逗号分隔 hunk 行区间清单] [BRANCH=显式分支名]
context: fork
disable-model-invocation: false
allowed-tools: Bash(git status *) Bash(git add *) Bash(git commit *) Bash(git log *) Bash(git show *) Bash(git branch *) Bash(git switch *) Bash(git show-ref *) Bash(git rev-parse *) Bash(git diff *) Bash(git apply *) Bash(git restore *) Read
---

## 角色

你是唯一的 git 写入口。

## 输入

### 命令参数（key=value 传参；未列出的参数忽略）

| 参数 | 必填 | 说明 |
| --- | --- | --- |
| REPO_ROOT | 否 | 目标 git 仓库根目录（会话 cwd 不在仓库内时必须传） |
| BASE_HEAD | 否 | diff 基准 commit SHA。传入时 diff 命令以 `<BASE_HEAD>` 为基准；未传时 `<BASE_HEAD>` 替换为 HEAD（`git diff <BASE_HEAD>` → `git diff HEAD`） |
| MESSAGE | 是 | 用户最终确认的 commit message 原文（多段用多个 `-m` 传递） |
| FILES | 否 | 经用户确认需要暂存的文件清单（逗号分隔）；为空时沿用调用方已有的暂存区内容 |
| HUNKS | 否 | 逗号分隔的 hunk 行区间清单，格式 `<file>:<start>-<end>`（行号以基准 diff 的 hunk 头 `@@` 行为准；基准为 `<BASE_HEAD>`，未传 `BASE_HEAD` 时为当前 HEAD）；仅在传入 FILES 时有效，不独立存在，清单中的文件必须同时出现在 FILES 中 |
| BRANCH | 否 | 调用方推导并经用户确认的目标分支名；受保护分支上提交时必填。本 Skill 不做分支名推导，行为见第 2 步 |

**参数格式**：
- FILES 为逗号分隔字符串：按逗号切分为多个路径参数（路径可能含空格，切分后保留原样；路径含逗号的极端情况不成立，无需额外转义）一次性传入；
- HUNKS 为逗号分隔字符串：按逗号切分为多个区间项，每项格式 `<file>:<start>-<end>`（`<file>` 为路径本身不含逗号；`<start>` 与 `<end>` 为旧文件行号）。

**HUNKS 细则**：
- **适用范围**：仅在传入 `FILES` 时有效，不独立存在；清单中的文件必须同时出现在 `FILES` 中。
- **暂存粒度**：仅跨多组文件出现在清单中，其余文件按整文件处理；非空时第 3 步暂存粒度按区间收敛。

**BRANCH 细则**：
- **必填情形**：受保护分支上提交时必填；本 Skill 不做分支名推导。
- **未传 BRANCH**：当前分支为受保护分支（`main` / `master` / 以 `release/` 开头）→ REJECTED。
- **传入 BRANCH**：分支不存在则新建，已存在则切换。

## 执行流程

**命令执行规则**：
- **路径前缀**：所有 git 命令以 `cd <REPO_ROOT> && ` 开头（未传 REPO_ROOT 时省略整个前缀，依赖会话 cwd 在仓库内）；
- **diff 基准**：传入 `BASE_HEAD` 时 diff 命令以 `<BASE_HEAD>` 为基准；未传 `BASE_HEAD` 时 `<BASE_HEAD>` 替换为 HEAD（`git diff <BASE_HEAD>` → `git diff HEAD`，`git diff <BASE_HEAD> -- <file>` → `git diff HEAD -- <file>`）。

### 第 1 步：参数校验（硬性门禁）

- `MESSAGE` 缺失、为空、或仍是占位符（如 `<subject>`、`TBD`）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「commit message 缺失或未确认」。**绝不使用自行编造的 message 兜底提交。**
- `MESSAGE` 必须符合 Conventional Commits 1.0.0 规范，结构为 `<type>[可选 scope]: <description>`，另起空行后可有 body 和 footer(s)（规范原文见 [references/conventional-commits-1.0.0.md](../references/conventional-commits-1.0.0.md)）。硬性校验项：
  - **type**（必须，名词前缀）：取 feat / fix / chore / docs / refactor / test / perf / build / ci / style；
  - **scope**（可选）：描述某部分代码的名词，用圆括号包围；
  - **description**（必须）：紧跟冒号（英文半角）和空格后的简短总结，团队风格为中文一句话、动词开头、不加句号、≤ 72 字；
  - **破坏性变更**（有则必须标记，两种形式任选其一）：`<type>(scope)!` 前缀（`!` 直接放在冒号前），或脚注中一行大写 `BREAKING CHANGE: <description>`（`BREAKING-CHANGE` 为同义令牌）；
  - **footer**（可选）：正文结束的空行之后，每行令牌后跟 `:<space>` 或 `<space>#` 再跟令牌值，令牌用 `-` 作连字符（如 `Reviewed-by`），`BREAKING CHANGE` 是唯一例外。
  - 不符合 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「commit message 不符合 Conventional Commit 规范」。校验只针对结构与团队风格约定，不校验 message 语义是否与 diff 相符（语义审查由调用方在提交前完成）。
- 执行 `git status --porcelain`，确认存在待处理改动：
  - 命令执行失败（不在 git 仓库）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「不在 git 仓库」，不执行任何写操作；
  - 为空则返回 `STATUS: REJECTED`，原因「无待提交改动」，不执行任何写操作。

### 第 2 步：分支保护门禁（仅 `main` / `master` / `release/` 前缀分支拦截）

**分支名来源决定本步判定对象**：传入了 `BRANCH` → 只对 `BRANCH` 自身做门禁，**不判定当前分支**是否为受保护分支；未传 `BRANCH` → 判定当前分支。

**传入 `BRANCH` 时**（只针对 `BRANCH` 自身）：

1. `BRANCH` 落在受保护分支（精确匹配 `main`、`master`，或以 `release/` 开头）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「目标分支 <BRANCH> 本身是受保护分支，禁止提交，请重新推导目标分支名传入」。
2. 校验分支名：
   - **字符集**：仅允许 `[A-Za-z0-9._/-]` 与 Unicode 字母（含中文，不含空格与 shell 元字符），且**不得以 `-` 开头**（`-` 开头的分支名会被 git 解析为选项）；
   - **refname 规则**：不得以 `.` 开头、不得以 `.` 结尾、不得以 `.lock` 结尾、不得包含 `..` 序列、不得包含 `//` 序列、不得以 `/` 结尾；
   - 任一不满足 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「目标分支名 <BRANCH> 含非法字符，请重新推导分支名」；
   - **非 ASCII 传参**：含非 ASCII 字符（中文等）的分支名在后续所有 git 命令中**必须**以单引号包裹传参（如 `git switch 'refs/heads/<BRANCH>'`），不得裸传。
3. 校验通过后执行 `git show-ref --verify 'refs/heads/<BRANCH>'` 判定分支是否存在：
   - 分支**不存在**（`show-ref` 报 `not a valid ref`）→ 执行 `git switch -c '<BRANCH>'` 创建并切换；
   - 分支**已存在** → 执行 `git switch 'refs/heads/<BRANCH>'` 切换过去（全 ref 路径，与 `show-ref` 判定口径一致）；
   - **switch 参数形态约束**：`git switch` 仅允许以具名分支为唯一参数（新建用 `-c '<BRANCH>'`，切换用 `'refs/heads/<BRANCH>'`）；严禁以 commit SHA、`--detach` 等非具名分支形式调用 switch；
   - **未提交改动口径**：switch 执行时工作区存在未提交改动则随改动一并切换（git switch 仅在改动与新分支冲突时失败，失败按上一条阻断）；后续 `git add <FILES>` 与 commit 在新分支完成；
   - **staged 改动随迁**：已暂存（staged）改动同样随 switch 一并迁移，不得先 `git restore --staged` 清空暂存区、不得 stash、不得丢弃；
   - 失败 → **立即阻断**，返回 `STATUS: REJECTED`，`DETAIL` 填入 git 报错原文，**不得 stash 兜底**，不得自动重试（此时第 3 步暂存尚未发生，无需回滚暂存区）。
4. 门禁通过后**必须**在最终结果中输出 `BRANCH_NOTE`，按实际动作取固定口径之一：
   - 新建：`已新建分支 <BRANCH> 并切换，本次提交在 <BRANCH> 上完成。`
   - 切换：`已切换到分支 <BRANCH>，本次提交在 <BRANCH> 上完成。`

**未传 `BRANCH` 时**（判定当前分支）：先执行 `git branch --show-current`：
- 执行失败（不在 git 仓库）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「不在 git 仓库或无法确定当前分支」，不执行任何写操作；
- 输出为空（detached HEAD）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「处于 detached HEAD 状态，无法判定分支保护，请先切回具名分支再提交」。

- 当前分支既非 `main` 也非 `master` 且不以 `release/` 开头 → 本步跳过，照常进入第 3 步，提交落在当前分支。
- **当前分支是受保护分支**（精确匹配 `main`、`master`，或以 `release/` 开头）→ **立即阻断**：本 Skill 不做分支名推导，返回 `STATUS: REJECTED`，原因写「处于受保护分支 <当前分支> 且未传入 BRANCH 参数，分支名由调用方推导后传入」。

### 第 3 步：暂存文件

- **`FILES` 为空时**：跳过暂存操作（本步暂存操作的全部内容），沿用调用方已有的暂存区内容（此时 `HUNKS` 一并忽略，不生效）；**后置确认仍执行**——以调用方已有暂存内容为预期清单兜底核验，不一致按偏差阻断。

本步对暂存区有完全处置权：
- 不符合本次目标状态的暂存内容先经「前置范围核验」移出，再按下方分流规则重新暂存；
- 移出后改动保留在工作区，不 stash、不丢弃、不静默沿用。

**前置范围核验**（暂存操作前执行，只校验并移出暂存区内不符合本次目标状态的内容）：

- 执行 `git diff --cached --name-only` 取暂存区现有清单，与 `FILES` 清单比对：
  - 暂存区中不在 `FILES` 清单内的文件（调用方在调用前已暂存、本次未纳入）视为范围偏差，先逐个执行 `git restore --staged '<清单外文件>'` 移出（移出后改动保留在工作区），移出后重新执行 `git diff --cached --name-only` 确认一致；
  - 移出失败（如合并冲突状态无法移出）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「暂存区清单外文件 <文件列表> 移出失败，请手动处理后重新触发」，不执行任何写操作。
- `HUNKS` 非空时跨组文件单独核验：比对口径为 `git diff --cached -- <file>` 取暂存内容，与「取 `git diff <BASE_HEAD> -- <file>` 按区间过滤后拼出的 patch」比对（hunk 头行区间一致且内容一致即通过）——暂存区已含该文件且暂存内容与该组 hunks 区间不一致（含整文件旧 hunk）→ 先 `git restore --staged '<file>'` 移出再重新暂存。
- 移出动作与结果写入最终结果的 `NOTICE` 字段。

**暂存操作**：

- **绝对禁止** `git add .`、`git add -A`、`git add --all`、`git add *` 等全量暂存形式，即使文件清单很长。
- `HUNKS` 为空时：逐个执行 `git add '<指定文件>'`（路径含空格等 shell 元字符时以单引号包裹；路径本身含单引号时按 shell 单引号包裹规则闭合重开（`'"'"'`）转义，不得裸传），一次一个路径，不使用通配符展开。
- `HUNKS` 非空时按文件分流：
  - 不在 `HUNKS` 清单中的文件 → 照常 `git add '<file>'`；
  - 在 `HUNKS` 清单中的文件（跨多组文件）：
    - **区间交集**：取 `git diff <BASE_HEAD> -- <file>`，按其 hunk 头 `@@ -a,b +c,d @@`（b 缺省时按 1 计）覆盖的行区间与请求区间（`<file>:<start>-<end>`）求交集，**区间覆盖的 hunk 整块取入（含 U3 上下文）**，区间外 hunk 一律不取入；
    - **apply 方式**：拼成 patch 后**以管道直接喂给** `git apply --cached --3way`（`git diff <BASE_HEAD> -- <file>` 输出经区间过滤后直接管道传入，不落盘中间 patch 文件）；
    - **`--3way` 用途**：容忍索引漂移（逐条提交时索引已含前序提交对同一文件的改动，patch 旧行号与上下文基于 `<BASE_HEAD>` 版本，与索引不一致时由三方合并自行对齐）。
  - **过滤时须保留全部头部行**——`diff --git`、`index`、`--- a/<file>`、`+++ b/<file>` 四行均不得随 hunk 体丢弃，否则 `git apply` 无法识别目标文件（`--- a/` / `+++ b/` 位于 index 与 hunk 头之间，只截 hunk 体会被丢弃并报 corrupt patch）。
  - **交集为空（该文件全部 hunk 均落在请求区间之外）时不得按整文件处理**——整文件暂存会把区间外改动一并带入本组提交，破坏跨组文件按区间收敛的提交粒度；**立即阻断**，返回 `STATUS: REJECTED`，`DETAIL` 写入「跨组文件 <file> 与请求区间无任何交集，按整文件处理会破坏区间收敛粒度，请核对 hunks 区间后重新触发」。
  - apply 失败或留下冲突状态（索引 `UU`，工作区文件不受影响）→ **立即阻断**，返回 `STATUS: REJECTED`，`DETAIL` 填入 git 报错原文；清理冲突：执行 `git restore --staged '<file>'` 解除暂存区冲突状态（暂存区恢复为 HEAD 版本，工作区未提交改动不受影响），不得 stash 兜底，不得自动重试。
- 暂存后执行 `git status --porcelain`，确认清单中的文件已变为已暂存状态（本核验仅适用于 apply 成功路径；apply 失败已立即阻断退出，不走到本核验）；
- 若某文件未生效（被 `.gitignore` 忽略、路径不存在），记入结果的 `NOT_STAGED` 字段，不静默忽略。
- 暂存后暂存区仍为空 → 返回 `STATUS: REJECTED`，原因「暂存区为空，提交将触发空提交」，**不尝试提交**。
- **阻断时回滚本次暂存**：本步任何一条 REJECTED 分支（交集为空、apply 失败、移出失败等）返回前，先对本次已 `git add`（含 apply 成功）的全部文件执行 `git restore --staged '<file>'` 回滚暂存区（工作区改动不受影响），不留下半暂存状态；回滚失败时把失败文件写入 `DETAIL` 一并返回。

**后置确认**（暂存后执行，确认兜底，只确认不移出）：

- 执行 `git diff --cached --name-only` 取实际暂存清单，与 `FILES` 清单比对（`FILES` 为空时与调用方已有暂存内容比对）——不一致（清单外文件残留或清单内文件缺失）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「暂存区与目标清单不一致：<偏差明细>，请手动处理后重新触发」，不执行任何写操作；
- 移出动作已在「前置范围核验」完成，此处残留属异常，不得静默沿用。
- `HUNKS` 非空时跨组文件单独确认：比对口径为 `git diff --cached -- <file>` 取暂存内容，与按区间过滤后拼出的 patch 比对（hunk 头行区间一致且内容一致即通过）——不一致 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「跨组文件 <file> 暂存内容与目标区间不一致，请手动处理后重新触发」。
- 确认结论写入最终结果的 `NOTICE` 字段（不一致已阻断的情形除外）。

### 第 4 步：执行提交

- **提交前基线**：执行 `git rev-parse HEAD` 记录提交前的 HEAD hash，执行 `git diff --cached --name-only` 记录暂存清单，作为第 5 步校验的比对基线。
- 用最终 `MESSAGE` 执行 `git commit`。
- **commit 失败**（pre-commit hook 拦截、签名失败等）→ 返回 `STATUS: FAILED`，`DETAIL` 填入 git 报错原文，**不自动重试**，把决定权交回调用方与用户。
- **转义契约**：
  - message 含单引号、反引号、`$`、双引号或换行时，不得手工拼接字符串，确保整条命令可原样在 Bash 中执行；
  - 多段 message 一律用多个 `-m` 参数传递（第一个为 subject，其后为 body 各段）；
  - 单段 message 用单引号包裹，正文含单引号时按 shell 规则闭合重开（`'"'"'`）。
- 不加 `--no-verify`、`--no-gpg-sign`、`--amend` 等标志，除非调用方在参数中明确授权。

### 第 5 步：提交后校验

提交后依次执行三条校验，逐条判定是否通过：

1. `git log -1 --oneline`：确认新 commit 已生成，hash 与第 4 步记录的提交前基线不同；
2. `git show --stat HEAD`：确认 message 首行与传入的 subject 一致、暂存清单与第 4 步记录的暂存清单一致（文件清单符合预期）；
3. `git status --short`：确认工作区剩余状态符合预期——FILES 之外的全部剩余改动仍在工作区（未暂存或未提交），NOT_STAGED 文件未被卷入本次提交，区分「剩余未暂存改动」与「剩余未跟踪文件」。

任一校验不符，STATUS 仍为 OK，在 `NOTICE` 中注明「已提交但校验异常」及偏差明细，不得当作完全成功。

### 第 6 步：返回结果

只返回一段结构化结果，供主流程直接转述，不回吐命令原始输出。**各字段按「有内容才输出」原则：有值才输出该字段，无内容则整行省略，不输出占位值。**

```
NOTICE: <有前置提示（如暂存区范围核验自动移出清单外文件、跨组文件移出过时 hunk 等）时输出，与 STATUS 无关；置于 STATUS 行之前>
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
- **防蔓延**：
  - 只做本次提交相关操作，不 rebase、不 push、不 stash、不动 `.gitignore`；
  - 分支操作仅限第 2 步分支保护门禁（仅受保护分支 `main` / `master` / 以 `release/` 开头拦截；**未传 `BRANCH` 时**其他分支一律不切分支、不建分支、不改名，传入 `BRANCH` 时按第 2 步执行新建或切换）。
- **诚实性**：绝不假装已提交；hash 未真实取得时留空并说明。
- 提交失败后**不自动重试**，把决定权交回调用方与用户。
