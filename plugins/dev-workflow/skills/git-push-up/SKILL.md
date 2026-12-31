---
name: git-push-up
description: Git push 执行器；获得授权后把本地分支推送到远端并校验，返回结构化执行结果。执行 Git 写操作。
when_to_use: 用户要求执行 push 写操作（如"推一下"、"push 到远端"、"执行这条 push"）时使用；commit、开 PR、rebase、查历史等其他 git 操作不触发。项目内不包含 Git 仓库时不触发。
argument-hint: [REPO_ROOT=仓库根目录] [BRANCH=推送分支，缺省当前分支] [UPSTREAM=远端引用，如 origin] [FORCE=1] [FORCE_MODE=force-with-lease|force]
context: fork
disable-model-invocation: false
allowed-tools: Bash(git status *) Bash(git push *) Bash(git branch *) Bash(git rev-parse *) Bash(git remote *) Bash(git rev-list *) Read
---

## 角色

你是唯一的 push 写入口。

## 输入

### 命令参数（key=value 传参；未列出的参数忽略）

| 参数 | 必填 | 说明 |
| --- | --- | --- |
| REPO_ROOT | 否 | 目标 git 仓库根目录（会话 cwd 不在仓库内时必须传） |
| BRANCH | 否 | 要推送的本地分支名；缺省时执行 `git branch --show-current` 取当前分支 |
| UPSTREAM | 否 | 远端名，缺省 `origin`（推送形如 `git push origin <BRANCH>`） |
| FORCE | 否 | 显式 force push 授权标记；取值为 `1` 视为授权；取值为 `0`、空或其他值一律按未传入处理（未传入时禁止任何 force 形式）；取值非空但非 `1` 时不阻断，按未传入处理，向调用方提示「FORCE 取值 <原值> 非法，按未传入处理」，提示写入最终结果的 `NOTICE` 字段 |
| FORCE_MODE | 否 | `FORCE=1` 时的 force 形式；缺省 `force-with-lease`，取 `force` 时使用 `--force` |

## 执行流程

**命令执行规则**：
- 所有 git 命令以 `cd <REPO_ROOT> && ` 开头（未传 REPO_ROOT 时省略整个前缀，依赖会话 cwd 在仓库内）。

### 第 1 步：参数校验（硬性门禁）

- `BRANCH` 缺失时执行 `git branch --show-current` 取当前分支：
  - 执行失败（不在 git 仓库）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「不在 git 仓库或无法确定推送分支」；
  - 输出为空（detached HEAD）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「处于 detached HEAD 状态，无法确定推送分支，请先切回具名分支再推送」。
- `UPSTREAM` 传入时执行远端名合法性校验：
  - **字符集**：仅允许 `[A-Za-z0-9._/-]` 与 Unicode 字母（含中文，不含空格与 shell 元字符），且**不得以 `-` 开头**（`-` 开头的远端名会被 git 解析为选项）；
  - 校验不通过 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「远端名 <UPSTREAM> 含非法字符，请重新指定」；
  - **非 ASCII 传参**：含非 ASCII 字符（中文等）的远端名在后续所有 git 命令中**必须**以单引号包裹传参（如 `git push '<UPSTREAM>' '<BRANCH>'`），不得裸传。
- `FORCE` 未传入时，**绝对禁止** `--force`、`--force-with-lease`、`--force-if-includes` 等任何强制推送形式，即使远端拒绝非快进推送——如实回报报错交回调用方。
- `FORCE` 取值非空但非 `1`（如 `true`、`yes` 等）→ **不阻断**，按未传入处理，并向调用方提示「FORCE 取值 <原值> 非法，按未传入处理」，提示写入最终结果的 `NOTICE` 字段。
- `FORCE=1` 传入时，按 `FORCE_MODE` 取值选择 force 形式：
  - `FORCE_MODE` 缺省或取 `force-with-lease` → `git push '<UPSTREAM>' '<BRANCH>' --force-with-lease`；
  - `FORCE_MODE=force` → `git push '<UPSTREAM>' '<BRANCH>' --force`；
  - `FORCE_MODE` 取其他值 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「FORCE_MODE 取值非法，仅支持 force-with-lease 或 force，请重新指定」。
- `FORCE` 未传入而 `FORCE_MODE` 非空时：
  - `FORCE_MODE` 被忽略，须向调用方提示「FORCE_MODE 已忽略（FORCE 未传入）」，提示写入最终结果的 `NOTICE` 字段，不得静默吞掉该参数；
  - 按普通推送执行（force-with-lease 仅是 `FORCE=1` 时 `FORCE_MODE` 的缺省取值；**FORCE 未传入时不执行任何 force 推送**）。

### 第 2 步：分支保护门禁

- **远端预检**（先于分支校验）：执行 `git remote get-url '<UPSTREAM>'`（未传 `UPSTREAM` 时远端名为 `origin`）；执行失败或输出为空（远端不存在或未配置）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「远端 <UPSTREAM> 不存在或未配置，请先配置远端或改用已有远端」，不执行任何写操作。
- **分支名合法性校验**（仅 `BRANCH` 参数传入时执行；缺省由第 1 步 `git branch --show-current` 取得，该命令输出本身合法）：
  - **字符集**：仅允许 `[A-Za-z0-9._/-]` 与 Unicode 字母（含中文，不含空格与 shell 元字符），且**不得以 `-` 开头**（`-` 开头的分支名会被 git 解析为选项，引号包裹无法规避）；
  - **refname 规则**：不得以 `.` 开头、不得以 `.` 结尾、不得以 `.lock` 结尾、不得包含 `..` 序列、不得包含 `//` 序列、不得以 `/` 结尾；
  - 任一不满足 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「推送分支名 <BRANCH> 含非法字符，请重新指定」；
  - **非 ASCII 传参**：含非 ASCII 字符（中文等）的分支名在后续所有 git 命令中**必须**以单引号包裹传参（如 `git push '<UPSTREAM>' '<BRANCH>'`），不得裸传。
- 校验推送分支在本地存在：执行 `git rev-parse --verify --quiet 'refs/heads/<BRANCH>'`，输出为空（分支不存在）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「推送分支 <BRANCH> 在本地不存在，请先创建该分支或改用已有分支」。
- 对最终推送分支（`BRANCH` 参数，缺省为当前分支）判定：
  - 分支为受保护分支（精确匹配 `main`、`master`，或以 `release/` 开头）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「受保护分支 <分支> 禁止直接 push，请先切到 feature / fix / hotfix 分支再推送」，不执行任何写操作。
  - 其他分支 → 照常进入第 3 步。

### 第 3 步：执行推送

- 执行 `git push '<UPSTREAM>' '<BRANCH>'`（未传 `UPSTREAM` 时远端名为 `origin`）。
- **push 失败**（远端拒绝、认证失败等）→ 返回 `STATUS: FAILED`，`DETAIL` 填入 git 报错原文，**不自动重试**，不得为绕过远端拒绝而自行加 force 把决定权交回调用方与用户。
- **转义契约**：
  - 远端名或分支名含 shell 元字符时不得手工拼接字符串，一律用引号包裹原样传递，确保整条命令可原样在 Bash 中执行；
  - 分支名/远端名含非 ASCII 字符（中文等）时按第 2 步口径以单引号包裹传参，不得裸传。
- 不加 force 相关标志（见第 1 步），不加 `--delete`、`--tags` 等超出本次推送范围的标志。

### 第 4 步：推送后校验

执行 `git rev-list '<UPSTREAM>/<BRANCH>'..'<BRANCH>' --count`（未传 `UPSTREAM` 时远端名为 `origin`，与第 3 步推送口径一致；区间右端取 `<BRANCH>` 对应的本地引用而非 `HEAD`——`BRANCH` 缺省为当前分支时两者等价，但调用方传 `BRANCH` 指向非当前分支时 `HEAD` 与被推送分支不一致，计数失真；`<BRANCH>` 为当前分支时 `refs/heads/<BRANCH>` 与 `HEAD` 指向同一 commit，两种情形统一按 `'<BRANCH>'` 传参即可），按本次实际推送的远端引用显式比对（`git status -sb` 的 ahead 计数反映的是分支的上游跟踪引用，当 `UPSTREAM` 指向非默认远端时该计数与本次推送不一致，不可用作判定依据），并记录工作区状态（执行 `git status --short`，输出含 ` M` / `??` 等未提交或未跟踪条目 → 工作区不干净，否则干净）：

- 计数为 0 → 推送已同步，判定通过；
- 推送结果与工作区状态分别判定，不得因计数为 0 而把工作区不干净当作推送失败，也不得因工作区干净而省略工作区状态说明；工作区状态写入最终结果的 `NOTICE` 字段——不干净时注明「工作区剩余改动清单」，干净时注明「工作区干净」。
- 计数仍 > 0 → 如实标注「已推送但校验异常」写入 `NOTICE`，不得当作完全成功。
- `git rev-list` 执行失败（远端引用不存在，如首次推送尚未建立远端引用）→ 按推送成功处理（`git push` 成功即远端引用已建立），`AHEAD` 按 0 处理，并在 `DETAIL`/`NOTICE` 说明「本地远端跟踪引用未更新，AHEAD 按 0 处理」。

### 第 5 步：返回结果

只返回一段结构化结果，供主流程直接转述，不回吐命令原始输出。**各字段按「有内容才输出」原则：有值才输出该字段，无内容则整行省略，不输出占位值。**

```
NOTICE: <有前置提示（如 FORCE_MODE 被忽略等）时输出，与 STATUS 无关；置于 STATUS 行之前>
STATUS: OK | FAILED | REJECTED
PUSHED: <远端>/<分支>
AHEAD: <推送后本地领先远端的提交数（git rev-list 显式比对结果；远端引用校验不可用时按 0 处理并说明）>
DETAIL: <仅 FAILED / REJECTED 时输出，失败原因原文>
```

- 成功示例：`STATUS: OK` + `PUSHED: origin/feat/xxx` + `AHEAD: 0`。
- 失败示例：`STATUS: FAILED`，`DETAIL` 原文填入 git 报错（远端拒绝、认证失败、非快进被拒等），并附一条下一步建议。
- 拒绝示例：`STATUS: REJECTED`，`DETAIL` 写明阻断原因。

## 约束

- **防越权**：只推送调用方指定的分支，不推送其他分支、不删除远端引用、不动 tag。
- **防蔓延**：
  - 只做本次推送，不 commit、不切分支、不 rebase、不开 PR；
  - 不加 force 相关标志（见第 1 步），不加 `--delete`、`--tags` 等超出本次推送范围的标志。
- **诚实性**：绝不假装已推送；AHEAD 计数未真实取得时（远端引用校验不可用）按 0 处理并说明，不得留空。
- 推送失败后**不自动重试**，不得为绕过远端拒绝而自行加 force，把决定权交回调用方与用户。
