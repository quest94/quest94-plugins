# quest94-plugins

Quest94 私有 Claude Code 插件市场，收录日常开发工作流 Skill。

## 结构

```text
.claude-plugin/marketplace.json   市场清单
plugins/
├── dev-workflow/                 日常开发工作流 Skill 合集
│   ├── skills/code-review/
│   ├── skills/git-commit-check/
│   ├── skills/git-commit-message/
│   ├── skills/git-commit-up/
│   ├── skills/use-git-commit/
│   └── skills/references/        共享规范引用文件
├── cross-validation/             交叉验证功能开发工作流 Skill 合集
│   ├── agents/cold-context-reviewer.md
│   └── skills/
│       ├── assumption-registry-build/
│       └── use-cross-validation/
└── docs-sync/                     文档同步 Skill 合集
    ├── skills/claude-md-merge/    CLAUDE.md 内容合并器
    │   └── fragments/             收录内容（人工维护）
    │       ├── project/<相对路径>/CLAUDE.md
    │       └── user/CLAUDE.md
    └── skills/output-style-sync/ output-style 内容同步器
        └── fragments/             收录内容（人工维护）
            ├── project/<name>.md
            └── user/<name>.md
```

## 安装

在 Claude Code 中注册并更新市场：

```bash
claude plugin marketplace add quest94/quest94-plugins
claude plugin marketplace update quest94-plugins
```

## 插件

### dev-workflow

日常开发工作流，包含提交前审查、提交信息生成、提交执行与代码审查，以及把三者串起来的提交流程调度。

Skill 细节以各 `SKILL.md` 为准；提交信息生成与执行遵循 [Conventional Commits 1.0.0](plugins/dev-workflow/skills/references/conventional-commits-1.0.0.md) 规范。

### cross-validation

Cross-verified Feature Development（交叉验证功能开发）工作流 Skill 合集：先建立假设登记表，再由冷上下文 reviewer 交叉验证。

### docs-sync

文档同步 Skill 合集。收录各级 CLAUDE.md 内容（人工维护于 `fragments/` 目录），按作用域合并到目标仓库：

- `fragments/project/<相对路径>/CLAUDE.md` → 项目根下对应路径；
- `fragments/user/CLAUDE.md` → `~/.claude/CLAUDE.md`；
- 原内容优先级更高，收录内容作为补充，冲突保留原内容；
- 目标目录不存在时跳过，不新建目录；
- 仅用户手动调用（`disable-model-invocation: true`），模型不自动触发。

收录流程：人工在 `fragments/` 下新增或编辑文件后，执行 `/docs-sync:claude-md-merge` 完成合并。

### docs-sync 的 output-style 同步

收录各级 output-style 文件（人工维护于 `skills/output-style-sync/fragments/` 目录），按作用域合并：

- `fragments/project/<name>.md` → `<项目根>/.claude/output-styles/<name>.md`；
- `fragments/user/<name>.md` → `~/.claude/output-styles/<name>.md`；
- 原内容优先级更高，收录内容作为补充，冲突保留原内容；
- 仅用户手动调用（`disable-model-invocation: true`），模型不自动触发。

收录流程：人工在 `fragments/` 下新增或编辑文件后，执行 `/docs-sync:output-style-sync` 完成同步。

## 维护约定

- 不维护显式版本号：以 git commit 为版本事实来源，仓库内不写 `version` 字段；每次 commit 即一个版本，`git log` 即版本历史。
- Skill 改动后需执行 `claude plugin marketplace update quest94-plugins` 才生效。
- 提交信息遵循 Conventional Commits 1.0.0，破坏性变更必须标记并写清迁移方案。
