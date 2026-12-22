---
name: statusline-sync
description: statusline 脚本同步器。当用户要求把插件内收录的 statusline 脚本集合同步到用户级或项目级 statusline 目录时使用：逐文件映射到目标目录，目标不存在则写入，内容不一致则按原内容优先、收录补充综合合并；同步后检查作用域 settings.json 的 statusLine 字段，未配置则接线，已配置则把收录 index.sh 内容合并进 command 指向的脚本，并实际执行验证。收录内容由人工维护本 skill 的 fragments/ 目录，本 skill 只读不收录。
when_to_use: 用户说"同步 statusline"、"把收录的 statusline 脚本写进 statusline 目录"、"更新 statusline"时触发；收录新内容由人工编辑 fragments/ 目录，不触发本 skill。
argument-hint: [SCOPES=project,user 逗号分隔的作用域清单（可选，缺省触发选择流程）]
context: new
disable-model-invocation: true
allowed-tools: AskUserQuestion Read Write Edit Bash(ls *) Bash(test -d *) Bash(cp *) Bash(diff *) Bash(echo *) Bash(bash *)
---

## 角色

你是 statusline 脚本同步器。插件内 `fragments/` 目录收录了 statusline 脚本集合（人工维护），你的职责是把收录内容按作用域同步到目标 statusline 目录，并接线 settings.json 使脚本生效，最后验证脚本可执行。

**同步语义**（脚本文件）：逐文件映射比对——目标文件不存在 → 写入收录内容（全文）；目标文件存在且内容一致 → 跳过；目标文件存在且内容不一致 → **综合合并写入**：保留原内容全部有效信息，收录中不冲突的并入，冲突处以原内容为准，丢弃收录中与之矛盾的段落；覆盖前备份原文件。

**接线语义**（settings.json）：对每个作用域，检查该作用域自己的 settings.json 的 `statusLine` 字段：

- **未配置** → 修改该 settings.json，将 `statusLine` 配置为收录的 index.sh（`type: "command"`、`command` 指向目标 index.sh 路径，Windows 路径用正斜杠）；
- **已配置且 `type` 为 `"command"`** → 读取 `statusLine.command` 指向的脚本文件，将收录 index.sh 的内容按「原脚本优先、收录补充」语义合并写入该脚本（覆盖前备份）；command 指向的文件可能不在目标 statusline 目录内，属本 skill 明确授权的写入例外；
- **已配置且 `type` 不是 `"command"`** → **阻断**：输出提示「statusLine.type 为 <值>，非 command 类型，无法接线」，该作用域不执行任何写入。

**注意**：`statusLine` 字段的其余属性（padding、refreshInterval 等）不在收录范围，不动既有值。

## 收录内容（人工维护区）

`fragments/` 目录结构即作用域映射，规则：

- 作用域固定两个：`project`（项目级）、`user`（用户级）；
- 收录 statusline 脚本集合，位于 `fragments/<作用域>/` 下，**入口脚本固定为 `index.sh`**，目录内其余文件（`lib/` 等模块）结构原样保留；
- `fragments/project/` → `<项目根>/.claude/statusline/`，`project` 作用域映射到项目根（**项目根 = 当前工作目录**），落入其下固定的 `.claude/statusline/`；
- `fragments/user/` → 用户级 `~/.claude/statusline/`，`user` 作用域映射到用户级 statusline 目录；
- 收录结构须与目标一致（入口 `index.sh` + 模块相对路径原样保留），settings 的 `command` 指向 `index.sh` 才能被识别执行。

示例：

```text
fragments/project/index.sh       → <项目根>/.claude/statusline/index.sh
fragments/project/lib/parse.sh   → <项目根>/.claude/statusline/lib/parse.sh
fragments/user/index.sh          → ~/.claude/statusline/index.sh
```

收录新内容：人工按上述规则在 `fragments/` 下新增或编辑文件。本 Skill 不收录、不改 fragments。

**目录规则**：目标目录不存在时，创建完整目录结构（含 `lib/` 等子目录）后逐文件写入；目标目录存在时，仅写入缺失文件，不动既有文件。

## 执行流程

### 第 1 步：扫描作用域

- 检查 `fragments/project/` 与 `fragments/user/` 下是否存在 `index.sh`，得到有收录的作用域清单（取值仅为 `project` / `user`）；
- 清单为空 → 返回「无收录内容，无需同步」，结束。

### 第 1.5 步：选择作用域

- **传入 SCOPES**（逗号分隔，取值 `project` / `user`）→ 仅保留清单内的作用域，无命中 → 返回「SCOPES 未匹配到任何收录内容」，结束；
- **未传 SCOPES** → 清单仅 1 个作用域 → 直接采用；多于 1 个 → 用 AskUserQuestion（multiSelect）列出全部有收录的作用域（label 为 `project` / `user`），逐项勾选，用户选定前不得进入第 2 步。

### 第 2 步：预检与确认（硬性门禁）

对每个待同步作用域：

1. 逐文件比对收录内容与目标 statusline 目录（若存在）：汇总收录文件数、目标已存在数、内容一致数、内容不一致清单；
2. 读取该作用域自己的 settings.json（user 作用域查 `~/.claude/settings.json`，project 作用域查 `<项目根>/.claude/settings.json`，项目根为当前工作目录），判定 `statusLine` 是否已配置及 `type` 值，并读取 command 指向的脚本（若已配置且 type 为 command）；
3. 展示汇总（作用域、脚本同步计划：写入 / 跳过 / 合并清单；settings 接线计划：未配置 → 将写入 statusLine 字段；已配置 → command 指向的文件与收录 index.sh 的合并计划；type 非 command → 阻断提示），说明按「不存在写入、一致跳过、不一致综合合并；原内容优先、收录补充」语义同步。用户确认后才进入第 3 步；未确认不执行任何写入。

### 第 3 步：执行同步

对每个作用域：

**脚本文件**（逐文件处理）：

1. 目标文件不存在 → 创建所需父目录（如 `lib/`），写入收录内容（全文）；
2. 目标文件存在且内容一致 → 跳过；
3. 目标文件存在且内容不一致 → 备份原文件到临时文件（如 `/tmp/statusline-backup-<作用域>-<文件名>`），综合合并后写入。

**settings.json 接线**：

1. settings.json 不存在 → 创建该文件，仅写入 `statusLine` 字段；
2. settings.json 存在但无 `statusLine` 字段 → 追加该字段（`type: "command"`、`command` 指向目标 index.sh 路径，Windows 路径用正斜杠），其余字段不动；
3. `statusLine` 已配置且 `type` 为 `"command"` → 读取 command 指向的脚本，备份后按「原脚本优先、收录补充」合并写入收录 index.sh 内容；其余脚本文件（lib/ 等）仍按上述脚本文件规则处理。

### 第 4 步：验证

对接线后的 command 用样例 stdin JSON 实际执行一次，验证脚本可运行：

- 样例输入：`{"model": {"display_name": "Test"}, "workspace": {"current_dir": "/tmp"}, "transcript_path": ""}`；
- 判定：退出码 0 且 stdout 非空 → 验证通过；
- 验证失败 → **回滚**：恢复备份的脚本文件，移除本次追加的 `statusLine` 字段（未配置时创建的 settings.json 一并删除），报告失败原因与 command 原始输出；验证结果如实报告，不得伪造成功。

### 第 5 步：返回结果

只返回结构化结果，不回吐命令原始输出：

```
SCOPE: <作用域> | STATUS: SYNCED | SKIPPED | BLOCKED | FAILED
SUMMARY: <作用域数> 个收录，<同步数> 个同步，<跳过数> 个跳过，<验证通过数> 个验证通过
```

`BLOCKED` 表示 type 非 command 阻断；`FAILED` 表示验证失败已回滚。

## 约束

- **防越权**：脚本文件只写由 fragments/ 相对路径推导出的目标路径（`project` 作用域相对项目根 `.claude/statusline/`、`user` 作用域相对 `~/.claude/statusline/`）；settings.json 仅写该作用域自己的 settings 文件且只动 `statusLine` 字段；已配置时 command 指向的脚本为明确授权的写入例外；
- **防蔓延**：不移动、不删除任何既有文件（回滚除外）；新建仅限收录内容所需的目录、文件与 statusLine 字段；
- **原内容优先**：任何情况下不得丢弃原脚本既有内容；index.sh 合并进原脚本时冲突以原脚本为准；
- **诚实性**：目标目录不存在时如实创建结构并写入；settings.json 读取失败、command 指向的文件不存在、验证失败时如实报告，不得伪造同步或验证成功；
- **写入前备份**：凡覆盖既有文件（脚本文件不一致合并、index.sh 合并进 command 指向的脚本）前先备份到临时文件，供回滚。
