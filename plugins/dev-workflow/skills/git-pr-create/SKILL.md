---
name: git-pr-create
description: PR 创建器；从 merge-base 起的提交区间自动生成 title/body，展示确认（或用户编辑）后调用 gh 创建 PR，返回 PR URL。创建 PR 写操作。
when_to_use: 用户要求创建 PR（如"开一个 PR"、"提个 PR 吧"）时使用；push、commit、查历史等其他 git 操作不触发。gh CLI 不可用时不触发。
argument-hint: [REPO_ROOT=仓库根目录] [BASE=目标基础分支，缺省仓库默认分支] [HEAD=源分支，缺省当前分支] [TITLE=指定标题原文] [BODY=指定正文原文]
context: fork
disable-model-invocation: false
allowed-tools: Bash(gh *) Bash(git status *) Bash(git branch *) Bash(git log *) Bash(git merge-base *) Bash(git remote *) Bash(git fetch *) Bash(git symbolic-ref *) Bash(git rev-parse *) Bash(git config *) Bash(printf *) Bash(rm -f *) Read
---

## 角色

你是 PR 创建器。产物是一份落库的 PR：title/body 从提交区间自动生成（或调用方显式提供），经确认后调用 `gh pr create` 创建。

## 输入

### 命令参数（key=value 传参；未列出的参数忽略）

| 参数 | 必填 | 说明 |
| --- | --- | --- |
| REPO_ROOT | 否 | 目标 git 仓库根目录（会话 cwd 不在仓库内时必须传） |
| BASE | 否 | 目标基础分支；缺省取仓库默认分支（`git symbolic-ref refs/remotes/origin/HEAD`，失败先探测其它远端的 `refs/remotes/<远端>/HEAD`，再回退 `git remote show '<首个远端>'`；解析口径见第 1 步） |
| HEAD | 否 | 源分支；缺省取当前分支（`git branch --show-current`） |
| TITLE | 否 | 调用方指定的 PR 标题原文；传入时跳过自动生成 |
| BODY | 否 | 调用方指定的 PR 正文原文；传入时跳过自动生成 |

## 执行流程

**命令执行规则**：
- 所有 git / gh 命令以 `cd <REPO_ROOT> && ` 开头（未传 REPO_ROOT 时省略整个前缀，依赖会话 cwd 在仓库内）。

### 第 1 步：环境与分支门禁（硬性）

- 执行 `gh --version`；失败（gh 未安装或不在 PATH）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「gh CLI 不可用，无法创建 PR」，不执行任何写操作。
- **分支名合法性校验**（先于推送探测与任何拼接命令）：`BASE`、`HEAD` 任一传入时校验该传入值；两者均缺省时校验解析出的当前分支（`git branch --show-current` 输出）：
  - **字符集**：仅允许 `[A-Za-z0-9._/-]` 与 Unicode 字母（含中文，不含空格与 shell 元字符），且**不得以 `-` 开头**（`-` 开头的分支名会被解析为选项）；
  - **refname 规则**：不得以 `.` 开头、不得以 `.` 结尾、不得以 `.lock` 结尾、不得包含 `..` 序列、不得包含 `//` 序列、不得以 `/` 结尾；
  - 任一不满足 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「分支名 <分支> 含非法字符，请重新指定」，不执行任何写操作；
  - **非 ASCII 传参**：含非 ASCII 字符（中文等）的分支名在后续所有 git / gh 命令中**必须**以单引号包裹传参（如 `git merge-base '<远端>/<BASE>' '<HEAD>'`，远端名同样按解析结果单引号包裹），不得裸传。
- `HEAD` 缺失时执行 `git branch --show-current`；失败（不在 git 仓库）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「不在 git 仓库或无法确定源分支」。
- `BASE` 缺失时执行 `git symbolic-ref refs/remotes/origin/HEAD` 取仓库默认分支；**失败时先探测其它远端**（执行 `git remote` 取远端列表，对每个远端逐个尝试 `git symbolic-ref refs/remotes/<远端>/HEAD`，取第一个成功者），探测无果再回退 `git remote show '<探测列表中首个远端>'`（执行 `git remote` 取远端列表；**列表为空（无任何远端配置）时直接停止向调用方索要 `BASE`**，不执行 `git remote show`；取列表首个远端名执行该命令；该命令在无 remote 或网络不可达时可能长时间阻塞，执行超时或失败 → 停止向调用方索要 `BASE`，**不臆造**）。
- **解析口径**：
  - `git symbolic-ref` 输出形如 `refs/remotes/origin/main`，须**剥离固定前缀 `refs/remotes/`（其后整段保留，不得取末段）**——多段分支名（`release/2.0`、`feature/foo` 等常见命名）含 `/`，取末段会把 `release/2.0` 截成 `2.0`，后续 `git merge-base 'origin/2.0'` 必然失败；
  - 剥离 `refs/remotes/` 前缀后得到 `<远端名>/<分支名>` 形态，按第一个 `/` 分割：其后整段为 `BASE`（首段为该 ref 所属远端，**仅用于解析验证**，不作为 merge-base 的远端参数——merge-base 所用远端统一由第 2 步第 1 条按 BASE 自身配置解析，避免两处解析结果冲突）；
  - `git remote show` 回退路径输出为多行文本，取含 `HEAD branch:` 行的**该行的分支名**作为 `BASE`（该行分支名本身为完整分支名，不含前缀，无需剥离；所属远端即该命令传入的远端名）。
  - 两种口径均须得完整分支名，不得把原始输出或截断结果直接当 `BASE`；解析出的 `BASE` 同样须通过本步开头的分支名合法性校验（口径一致），不通过 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「分支名 <BASE> 含非法字符，请重新指定」；
  - 解析失败则停下来向调用方索要 `BASE`，**不臆造**。
- `HEAD` 为受保护分支（精确匹配 `main`、`master`，或以 `release/` 开头）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「受保护分支 <HEAD> 不能作为 PR 源分支，请先切到 feature / fix / hotfix 分支再创建 PR」。
- `HEAD` 与 `BASE` 相同 → **立即阻断**，返回 `STATUS: REJECTED`，原因写「源分支与基础分支相同，无内容差异可提 PR」。
- 执行 `git status --short`：存在未提交改动或未跟踪文件 → 如实提示「工作区仍有未提交改动，将不纳入本 PR」，**不阻断**（是否先提交由调用方决定），提示写入最终结果的 `NOTICE` 字段（见第 4 步）。
- 执行 `git rev-parse --verify --quiet '<实际分支名>@{push}'` 判定源分支已推送到远端：
  - **第一手段（`@{push}` 引用）**：引用存在即该分支曾被推送，且 `@{push}` 自带远端信息，无需另行取远端名；引用存在时**再比对 `git rev-parse HEAD` 与 `git rev-parse '<实际分支名>@{push}'` 的 commit hash**——一致 → 已推送；不一致 → 视为已推送但**存在未推送提交**，在 `NOTICE` 中提示「源分支存在未推送的本地提交，`gh pr create` 将基于远端落后状态创建 PR，如需远端同步请先执行 push」；
  - **第二手段（配置远端比对）**：`@{push}` 引用不存在时，**再取该分支配置的远端名**（执行 `git config --get 'branch.<实际分支名>.remote'`，输出为空则取缺省 `origin`；config 键名含非 ASCII 字符（中文分支名）时，不同 git 版本对键名编码处理不一致，`--get` 可能返回空——按缺省 `origin` 处理，不得因此阻断），执行 `git rev-parse --verify --quiet '<远端名>/<实际分支名>'` 与 `git rev-parse --verify --quiet '<实际分支名>'` 取两者 commit hash 比对（均存在且一致亦视为已推送；任一不可用则跳过该比对）；
  - **中间态口径**：分支已配置 upstream 但从未推送时，`@{push}` 引用不存在且 `<远端名>/<实际分支名>` 本地引用亦不存在——两种手段均不可用，按「源分支未推送」处理，提示口径与不推送一致，无需单独分支表述；
  - **判定口径局限**：该回退比对基于本地 remote-tracking 引用（`<远端名>/<实际分支名>`），引用未 fetch 过时可能本地与远端已分叉却比对一致而误报「已推送」——判定为已推送时在 `NOTICE` 中注明「依据本地远端跟踪引用判定，未经 fetch 校验」；
  - **未推送判定**：两种手段均不可用或结果不一致 → 视为**源分支未推送**，如实提示「源分支 <实际分支名> 尚未推送到远端，将按远端落后状态创建 PR，如需远端同步请先执行 push」，写入最终结果的 `NOTICE` 字段，**不阻断**。
- `<实际分支名>` 取 `HEAD` 参数，缺省时取当前分支（`git branch --show-current`），与本步解析口径一致。

### 第 2 步：生成 title/body

`TITLE` 或 `BODY` 任一传入时的处理：
- 只使用传入值，另一侧缺省时按下文生成规则补全；
- 两者都传入时跳过本步（title/body 均已由调用方提供，无需生成），直接进入第 3 步。
- **确认口径**：调用方显式提供的 TITLE/BODY 无需再展示确认（调用方已确认过其内容）；自动生成的一侧（即使是补全侧）仍须按第 2 步第 5 条展示确认后才可进入第 3 步。

两者都未传入时，自动生成：

1. **解析基础分支远端名**（`git merge-base` 与 `git fetch` 所用远端，不得硬编码 `origin`）：执行 `git config --get 'branch.<BASE>.remote'`（键名含非 ASCII 时按缺省 `origin` 处理，不得因此阻断），输出为空则取缺省 `origin`；解析结果记为 `<BASE远端>`。
2. **刷新基础分支远端跟踪引用**：执行 `git fetch '<BASE远端>' '<BASE>'`（本地 remote-tracking 引用可能过期——远端已合并的旧 PR 提交会被旧引用排除在 merge-base 之外，导致区间内混入已落库提交；fetch 失败不阻断，继续按第 3 条执行）。
3. 执行 `git merge-base '<BASE远端>/<BASE>' '<HEAD>'` 取分叉点 commit；失败（远端缺失、基础分支未 fetch 等）→ 先执行 `git fetch '<BASE远端>' '<BASE>'` 后重试一次，仍失败 → **立即阻断**，返回 `STATUS: REJECTED`，`DETAIL` 写明报错原文并向调用方索要 `BASE` 或排查远端可达性，**不臆造分叉点**。
4. 执行 `git log --format='%H%n%s%n%b%x00' '<merge-base>'..'<HEAD>'` 取区间内提交列表（**须取 body 原文**——BREAKING CHANGE footer 判定依赖 body 数据，仅 `--oneline` 的 subject 无 body，footer 判定不可达）；条目以空字节分隔（提交 hash / subject / body 三段），解析后按提交 hash 去重。
5. **生成规则**：
   - title：
     - **来源与截断**：取区间内最相关的一条提交 subject，去除 Conventional Commits 前缀（`type(scope)?: `，带 scope 与无 scope 两种形式均去除，含破坏性变更 `!` 形式如 `feat(api)!: `），≤ 50 字（按 Unicode 字符数计，非字节数——中文 subject 按 UTF-8 字节数计会相差约 3 倍）；去前缀后超 50 字时截断至 ≤ 50 字——**截断口径分文本类型**：含空格的西文文本按完整词边界截断（不得在词中间截断导致语义破碎）；无空格分词的 CJK 文本（中文、日文等）无词边界可判，按字符位置截断至 ≤ 50 字；混合文本按西文词边界截断、CJK 字符视为完整单元；截断时保留原 subject 的核心语义；
     - **相关性排序**：按固定优先级排序取第一条命中——**「BREAKING CHANGE 标记的提交」判定口径为 subject 含破坏性前缀 `!`（如 `feat(api)!: `）或 body 含 `BREAKING CHANGE` / `BREAKING-CHANGE` footer 任一命中**（两种形式任取其一即视为破坏性提交，优先级最高）** > `feat` > `fix` > 其余类型（refactor / chore / docs / test / build / ci / style 按此序）**；同优先级多条时取区间内时间最新的那条；同一条提交同时命中多档时按最高档取；
     - **其余类型段内排序**：「其余类型」段内先按类型序（refactor > chore > docs > test > build > ci > style）取第一条命中，同类型多条时再取区间内时间最新的那条；
     - **空区间**：区间内无提交（空区间）→ **立即阻断**，返回 `STATUS: REJECTED`，原因写「源分支相对 <BASE> 无提交差异，<缺失侧> 无从生成，无法创建 PR」——<缺失侧> 指自动生成的那一侧（title 与 body 均自动生成时为 title；仅 body 自动生成时为 body；仅 title 自动生成时为 title）。
   - body：`## 变更内容` 段落逐条列出区间内各提交（编号 + subject 原文）；区间内提交 > 10 条时按类型压缩归类（feat / fix / chore 等各一段），不逐条堆砌（阈值 10 条为默认经验值，调用方可显式要求更低阈值时从其要求）。
6. 生成结果必须展示给调用方确认，确认前**不得**调用 `gh pr create`。

### 第 3 步：创建 PR

- 执行 `gh pr create --base '<BASE>' --head '<HEAD>' --title '<TITLE>' --body '<BODY>'`；
- **gh pr create 失败**（认证失败、远端拒绝、重复 PR 等）→ 返回 `STATUS: FAILED`，`DETAIL` 填入 gh 报错原文，**不自动重试**，把决定权交回调用方与用户；
- **未推送提交口径**：存在未推送提交时仍照常执行 `gh pr create`（gh 自行处理推送），`NOTICE` 提示调用方可先执行 push 再创建 PR；
- **临时文件清理**：`rm -f '<临时文件路径>'` 失败（文件不存在或权限不足）→ 清理失败记入 `NOTICE`，不影响 PR 创建结果；
- **转义契约**：标题或正文含换行、双引号、单引号、反引号、`$` 等 shell 元字符时不得手工拼接字符串，确保整条命令可原样在 Bash 中执行；
- **单引号处理**：单引号包裹下正文含单引号时按 shell 规则闭合重开（`'"'"'`）；
- **多段 body 传递**：`--body` 是单值 flag，多段 body 不得用多个 `--body` 参数传递（重复传参只会覆盖而非拼接），多段正文须改用 `--body-file` 传文件路径——此时先执行 `printf '%s' '<多段正文原文>' > '<临时文件路径>'`（正文含单引号时按 shell 单引号包裹规则闭合重开（`'"'"'`））写入临时文件；`gh pr create` 完成后执行 `rm -f '<临时文件路径>'` 清理（`allowed-tools` 已含 `Bash(rm -f *)`，无权限缺口）；
- **临时文件路径**：取会话临时目录、不得落在仓库工作区内——优先取 `TMPDIR` 环境变量（未设置时取 `/tmp`），拼接唯一文件名（如 `<TMPDIR>/pr-body-<进程标识>.md`）；解析出的目录仍落在仓库工作区内（`TMPDIR` 被误指向仓库内）时改用 `/tmp` 拼接。
- 不加 `--draft`、`--squash`、`--merge` 等合并策略标志，除非调用方在参数中明确要求。

### 第 4 步：返回结果

只返回一段结构化结果，供主流程直接转述，不回吐命令原始输出。**各字段按「有内容才输出」原则：有值才输出该字段，无内容则整行省略，不输出占位值。**

```
NOTICE: <有前置提示（工作区未提交改动、源分支未推送等）时输出，与 STATUS 无关；置于 STATUS 行之前>
STATUS: OK | FAILED | REJECTED
PR_URL: <仅 STATUS=OK 时输出，gh 返回的 PR URL>
TITLE: <仅 STATUS=OK 时输出，实际落库的标题>
BASE: <仅 STATUS=OK 时输出，基础分支>
HEAD: <仅 STATUS=OK 时输出，源分支>
DETAIL: <仅 FAILED / REJECTED 时输出，失败原因原文>
```

- 成功示例：`STATUS: OK` + `PR_URL: https://github.com/.../pull/12`。
- 失败示例：`STATUS: FAILED`，`DETAIL` 原文填入 gh 报错（认证失败、远端拒绝、重复 PR 等），并附一条下一步建议。
- 拒绝示例：`STATUS: REJECTED`，`DETAIL` 写明阻断原因。

## 约束

- **防越权**：只创建本次指定的 PR，不自行改标题、不合并、不关闭、不评论。
- **防蔓延**：只做创建 PR 这一件事，不 commit、不 push、不切分支；body 临时文件的创建与清理属创建 PR 的必要辅助，不视为蔓延。
- **诚实性**：绝不假装已创建；URL 未真实取得时留空并说明。
- 创建失败后**不自动重试**，把决定权交回调用方与用户。
