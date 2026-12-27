# quest94-plugins

Quest94 私有 Claude Code 插件市场，收录日常开发工作流 Skill。

## 结构

```text
.claude-plugin/marketplace.json          市场清单
plugins/
├── dev-workflow/                 日常开发工作流 Skill 合集
│   └── skills/
│       ├── code-review/         代码审查：定位真实缺陷与风险，不纠结风格
│       ├── git-commit-check/    提交前只读审查：风险、敏感信息与潜在 bug
│       ├── git-commit-message/  提交信息生成：Conventional Commits 文本
│       ├── git-commit-up/       提交执行：git add + commit 落库与校验，受保护分支拦截；分支切换仅在 BRANCH_PROTECTED 有值且经用户确认后执行
│       ├── git-pr-create/       PR 创建：提交区间自动生成 title/body，gh 落库
│       ├── git-push-up/         push 执行：受保护分支拦截，force 需显式授权
│       ├── use-git-commit/      提交流程总调度：串联审查、生成与执行
│       └── references/          共享规范引用文件
├── cross-validation/             交叉验证功能开发工作流 Skill 合集
│   ├── agents/                  冷上下文 reviewer 代理
│   └── skills/
│       ├── assumption-registry-build/  假设登记表构建：隐性假设显式化
│       └── use-cross-validation/       7 阶段交叉验证工作流
└── docs-sync/                    文档同步 Skill 合集
    └── skills/
        ├── claude-md-merge/     CLAUDE.md 内容合并器（收录内容见 fragments/，人工维护）
        ├── output-style-sync/   output-style 内容同步器（收录内容见 fragments/，人工维护）
        └── statusline-sync/     statusline 脚本同步器（收录内容见 fragments/，人工维护）
```

## 安装

在 Claude Code 中注册并更新市场：

```bash
claude plugin marketplace add quest94/quest94-plugins
claude plugin marketplace update quest94-plugins
```

## 插件

### dev-workflow

日常开发工作流，包含提交前审查、提交信息生成、提交执行、push 与 PR 创建，以及把提交与推送串起来的提交流程调度。分支切换仅在 BRANCH_PROTECTED 有值且经用户确认后执行。

Skill 细节以各 `SKILL.md` 为准；提交信息生成与执行遵循 [Conventional Commits 1.0.0](plugins/dev-workflow/skills/references/conventional-commits-1.0.0.md) 规范。

### cross-validation

Cross-verified Feature Development（交叉验证功能开发）工作流 Skill 合集：先建立假设登记表，再由冷上下文 reviewer 交叉验证。

### docs-sync

文档同步 Skill 合集。收录各级 CLAUDE.md 内容（人工维护于 `fragments/` 目录），按作用域同步到目标仓库：

- `fragments/project/<相对路径>/CLAUDE.md` → 项目根下对应路径；
- `fragments/user/CLAUDE.md` → `~/.claude/CLAUDE.md`；
- 目标不存在则写入全文，一致则跳过，不一致自动综合合并（无冲突差异两边都保留），仅冲突部分两步询问由用户选择（全部以收录覆盖冲突 / 逐项选择）；
- 目标目录不存在时跳过，不新建目录；
- 仅用户手动调用（`disable-model-invocation: true`），模型不自动触发。

收录流程：人工在 `fragments/` 下新增或编辑文件后，执行 `/docs-sync:claude-md-merge` 完成同步。

### docs-sync 的 output-style 同步

收录各级 output-style 文件（人工维护于 `skills/output-style-sync/fragments/` 目录），按作用域同步：

- `fragments/project/<name>.md` → `<项目根>/.claude/output-styles/<name>.md`；
- `fragments/user/<name>.md` → `~/.claude/output-styles/<name>.md`；
- 目标不存在则写入全文，一致则跳过，不一致自动综合合并（无冲突差异两边都保留），仅冲突部分两步询问由用户选择（全部以收录覆盖冲突 / 逐项选择）；
- 仅用户手动调用（`disable-model-invocation: true`），模型不自动触发。

收录流程：人工在 `fragments/` 下新增或编辑文件后，执行 `/docs-sync:output-style-sync` 完成同步。

### docs-sync 的 statusline 同步

收录各级 statusline 脚本集合（人工维护于 `skills/statusline-sync/fragments/` 目录），按作用域同步：

- `fragments/project/` → `<项目根>/.claude/statusline/`（入口脚本固定 `index.sh` + `lib/` 等模块结构原样保留）；
- `fragments/user/` → `~/.claude/statusline/`；
- 目标文件不存在则写入，一致则跳过，不一致自动综合合并（无冲突差异两边都保留），仅冲突部分两步询问由用户选择（全部以收录覆盖冲突 / 逐项选择），覆盖前备份；
- 同步后接线 settings.json：未配置 `statusLine` 字段则写入（type 为 command，command 指向 index.sh）；已配置则与收录 index.sh 同样按合并/冲突语义处理，type 非 command 时阻断；
- 接线后用样例 stdin JSON 实际执行验证，验证失败回滚并报告；
- 仅用户手动调用（`disable-model-invocation: true`），模型不自动触发。

收录流程：人工在 `fragments/` 下新增或编辑文件后，执行 `/docs-sync:statusline-sync` 完成同步。

## 维护约定

- 不维护显式版本号：以 git commit 为版本事实来源，仓库内不写 `version` 字段；每次 commit 即一个版本，`git log` 即版本历史。
- Skill 改动后需执行 `claude plugin marketplace update quest94-plugins` 才生效。
- 提交信息遵循 Conventional Commits 1.0.0，破坏性变更必须标记并写清迁移方案。
- 插件描述双写：`marketplace.json` 与各插件 `.claude-plugin/plugin.json` 的 `description` 须逐字一致，每次增删 skill 或改插件定位后两处同步更新。
- 各 skill 自给自足：非必要不引用其它 skill 的条件/逻辑说明，只同步条件与逻辑本身；非必要也不必说明其它 skill 的依赖。
