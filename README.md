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
└── cross-validation/             交叉验证功能开发工作流 Skill 合集
    ├── agents/cold-context-reviewer.md
    └── skills/
        ├── assumption-registry-build/
        └── use-cross-validation/
└── docs-sync/                     文档同步 Skill 合集
    └── skills/claude-md-merge/    CLAUDE.md 内容合并器（收录内容人工维护于 fragments/）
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

## 维护约定

- 不维护显式版本号：以 git commit 为版本事实来源，仓库内不写 `version` 字段；每次 commit 即一个版本，`git log` 即版本历史。
- Skill 改动后需执行 `claude plugin marketplace update quest94-plugins` 才生效。
- 提交信息遵循 Conventional Commits 1.0.0，破坏性变更必须标记并写清迁移方案。
