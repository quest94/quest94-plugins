---
name: statusline-sync
description: statusline 脚本同步器。当用户要求把插件内收录的 statusline 脚本集合同步到用户级或项目级 statusline 目录时使用：无冲突差异自动综合合并（脚本须整体语义合并，禁止文本拼接），两边内容都保留；仅冲突部分两步询问由用户选择（全部以收录覆盖冲突部分 / 逐项选择）；同步后检查作用域 settings.json 的 statusLine 字段，未配置则接线，已配置则与收录 index.sh 同样按合并/冲突语义处理，并实际执行验证（语法检查 + 样例执行），失败回滚。收录内容由人工维护本 skill 的 fragments/ 目录，本 skill 只读不收录。
when_to_use: 用户说"同步 statusline"、"把收录的 statusline 脚本写进 statusline 目录"、"更新 statusline"时触发；收录新内容由人工编辑 fragments/ 目录，不触发本 skill。
argument-hint: [SCOPES=project,user 逗号分隔的作用域清单（可选，缺省触发选择流程）]
context: new
disable-model-invocation: true
allowed-tools: AskUserQuestion Read Write Edit Bash(ls *) Bash(test -d *) Bash(cp *) Bash(diff *) Bash(echo *) Bash(bash *)
---

## 角色

你是 statusline 脚本同步器。插件内 `fragments/` 目录收录了 statusline 脚本集合（人工维护），你的职责是把收录内容按作用域同步到目标 statusline 目录，并接线 settings.json 使脚本生效，最后验证脚本可执行。

**同步语义**（脚本文件）：
- **逐文件映射比对**：
  - 目标文件不存在 → 写入收录内容（全文）；
  - 目标文件存在且内容一致 → 跳过；
  - 目标文件存在且内容不一致 → **自动综合合并**：
    - 不冲突差异部分两边都保留（收录改动并入，目标独有保留）；
    - 仅冲突部分（同一段代码两边都改、逻辑矛盾）两步询问由用户选择（全部以收录覆盖冲突部分 / 逐项选择），冲突未选前不写入；
    - 冲突为空时直接完成，无需询问。
- **脚本合并须整体语义合并**：先完整读懂两边脚本（函数逻辑、变量名与引用、source 依赖顺序），再产出语义连贯的合并版，禁止文本拼接式合并（拼接会产出函数断裂、引用悬空、顺序错乱的坏脚本）。

**接线语义**（settings.json）：对每个作用域，检查该作用域自己的 settings.json 的 `statusLine` 字段：

- **未配置** → 修改该 settings.json，将 `statusLine` 配置为收录的 index.sh（`type: "command"`、`command` 指向目标 index.sh 路径，Windows 路径用正斜杠）；
- **已配置且 `type` 为 `"command"`** → 读取 `statusLine.command` 指向的脚本文件，与收录 index.sh 比对：
  - 内容一致 → 跳过；
  - 内容不一致 → 同样按「自动综合合并，冲突两步询问」处理（由用户决定冲突部分以收录覆盖）；
  - command 指向的文件可能不在目标 statusline 目录内，属本 skill 明确授权的比对与（用户选择覆盖后的）写入例外；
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

收录新内容：人工按上述规则在 `fragments/` 下新增或编辑文件。本 Skill 不收录、不改 fragments。收录流程：人工编辑 fragments/ 后执行 `/docs-sync:statusline-sync` 完成同步。

**目录规则**：目标目录不存在时，创建完整目录结构（含 `lib/` 等子目录）后逐文件写入；目标目录存在时，仅写入缺失文件，不动既有文件。

## 执行流程

### 第 1 步：扫描作用域

- 检查 `fragments/project/` 与 `fragments/user/` 下是否存在 `index.sh`，得到有收录的作用域清单（取值仅为 `project` / `user`）；
- 清单为空 → 返回「无收录内容，无需同步」，结束。

### 第 1.5 步：选择作用域

- **传入 SCOPES**（逗号分隔，取值 `project` / `user`）→ 仅保留清单内的作用域，无命中 → 返回「SCOPES 未匹配到任何收录内容」，结束；
- **未传 SCOPES** → 清单仅 1 个作用域 → 直接采用；清单多于 1 个 → 以多选选项形式列出全部有收录的作用域（选项文案为 `project` / `user`），逐项勾选：
  - 用户选定前不得进入第 2 步。

### 第 2 步：预检与确认（硬性门禁）

对每个待同步作用域：

1. 逐文件比对收录内容与目标 statusline 目录（若存在）：汇总收录文件数、目标已存在数、内容一致数、内容不一致清单；
2. 读取该作用域自己的 settings.json（user 作用域查 `~/.claude/settings.json`，project 作用域查 `<项目根>/.claude/settings.json`，项目根为当前工作目录），判定 `statusLine` 是否已配置及 `type` 值，并读取 command 指向的脚本（若已配置且 type 为 command）；读取失败或 command 指向的文件不存在时按下列分支处理：
   - **settings.json 读取失败** → 记入报告，该作用域 settings 接线标记 FAILED（如实报告，不执行写入）；
   - **已配置且 type 为 command 但 command 指向的文件不存在** → 记入报告，该作用域标记 BLOCKED；
3. 展示汇总（作用域、脚本同步计划：写入 / 跳过 / 合并清单 / 冲突清单；settings 接线计划：未配置 → 将写入 statusLine 字段；已配置 → command 指向的文件与收录 index.sh 一致则跳过，不一致则按合并/冲突处理；type 非 command → 阻断提示），内容不一致时附分析清单：
   - 不冲突差异一行：`<文件> | 位置: <函数/段> | 分析: 收录改动 <X> 与目标改动 <Y> 不冲突，两边保留`；
   - 冲突一行：`<文件> | 位置: <函数/段> | 分析: 收录为 <X> / 目标为 <Y>`；
   - 说明按「不冲突自动合并，冲突两步询问由用户选择」语义同步；
   - 用户确认后才进入第 3 步；未确认不执行任何写入。

### 第 3 步：执行同步

对每个作用域：

**脚本文件**（逐文件处理）：

1. 目标文件不存在 → 创建所需父目录（如 `lib/`），写入收录内容（全文）；
2. 目标文件存在且内容一致 → 跳过；
3. 目标文件存在且内容不一致 → 自动综合合并（整体语义合并：产出连贯脚本，禁止文本拼接）：
   1. 不冲突差异部分直接合并写入（收录改动并入，目标独有保留）；
   2. 冲突部分为空 → 完成，无需询问；
   3. 冲突部分非空 → 覆盖前备份原文件，两步询问：
      1. 第一步以选项形式单选——「全部以收录覆盖冲突」「逐项选择」，附冲突分析清单：
         - **全部以收录覆盖冲突** → 以收录覆盖全部冲突部分。
         - **逐项选择** → 第二步以多选选项形式（按冲突条目粒度）列出全部冲突（选项文案为文件+位置，选项说明为分析行），用户勾选后仅覆盖勾选条目。
      - 用户完成选择前不写入冲突部分。

**settings.json 接线**：

1. settings.json 不存在 → 创建该文件，仅写入 `statusLine` 字段；
2. settings.json 存在但无 `statusLine` 字段 → 追加该字段（`type: "command"`、`command` 指向目标 index.sh 路径，Windows 路径用正斜杠），其余字段不动；
3. `statusLine` 已配置且 `type` 不是 `"command"` → **阻断**：不执行写入，该作用域标记 BLOCKED；
4. `statusLine` 已配置且 `type` 为 `"command"` → 比对 command 指向的脚本与收录 index.sh：
   - 一致 → 跳过；
   - 不一致 → 同样按「自动综合合并，冲突两步询问」处理；
   - 其余脚本文件（lib/ 等）仍按上述脚本文件规则处理。

### 第 4 步：验证

对每个作用域按 STATUS 状态分流验证：

- **BLOCKED**（type 非 command，阻断未接线）、**FAILED**（settings.json 读取失败，未接线）与 **REPORTED**（冲突部分未写入，仅不冲突部分已自动合并）作用域 → 跳过验证，如实标记状态返回；
- 其余作用域对接线后的 command 用样例 stdin JSON 实际执行一次，验证脚本可运行：

- 先语法检查：`bash -n <command 指向的脚本>`，语法错误即失败；
- 再实际执行：样例输入 `{"model": {"display_name": "Test"}, "workspace": {"current_dir": "/tmp"}, "transcript_path": ""}`；
- 判定：语法检查通过、退出码 0 且 stdout 非空 → 验证通过；
- 验证失败 → **回滚**：
  - 恢复备份的脚本文件；
  - 移除本次追加的 `statusLine` 字段（未配置时创建的 settings.json 一并删除）；
  - 报告失败原因与 command 原始输出；
  - 验证结果如实报告，不得伪造成功。

### 第 5 步：返回结果

只返回结构化结果，不回吐命令原始输出：

```
SCOPE: <作用域> | STATUS: SYNCED | SKIPPED | BLOCKED | FAILED | REPORTED
SUMMARY: <作用域数> 个收录，<同步数> 个同步，<跳过数> 个跳过，<报告数> 个冲突待用户选择，<验证通过数> 个验证通过
```

`BLOCKED` 表示 type 非 command 阻断或 command 指向的文件不存在；`FAILED` 表示 settings.json 读取失败或验证失败已回滚；`REPORTED` 表示存在冲突部分、不冲突部分已自动合并，冲突待用户选择。

## 约束

- **防越权**：脚本文件只写由 fragments/ 相对路径推导出的目标路径（`project` 作用域相对项目根 `.claude/statusline/`、`user` 作用域相对 `~/.claude/statusline/`）；settings.json 仅写该作用域自己的 settings 文件且只动 `statusLine` 字段；已配置时 command 指向的脚本为用户选择覆盖后的明确授权写入例外；
- **防蔓延**：不移动、不删除任何既有文件（回滚除外）；新建仅限收录内容所需的目录、文件与 statusLine 字段；
- **原内容优先**：不冲突差异自动合并时两边内容都保留；冲突部分不得自动覆盖，经两步询问由用户选择；
- **诚实性**：目标目录不存在时如实创建结构并写入；settings.json 读取失败、command 指向的文件不存在、验证失败时如实报告，不得伪造同步或验证成功；
- **写入前备份**：凡覆盖既有文件（用户选择以收录覆盖冲突时）前先备份到临时文件（如 `/tmp/statusline-backup-<作用域>-<文件名>`），供回滚。
