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
│       ├── git-commit-up/       提交执行：git add + commit 落库与校验，受保护分支拦截；分支名经用户确认后执行
│       ├── git-pr-create/       PR 创建：提交区间自动生成 title/body，gh 落库
│       ├── git-push-up/         push 执行：受保护分支拦截，force 需显式授权
│       ├── use-git-commit/      提交流程总调度：串联审查、生成与执行
│       └── references/          共享规范引用文件
├── cross-validation/             交叉验证功能开发工作流 Skill 合集
│   ├── agents/                  冷上下文 reviewer 代理
│   └── skills/
│       ├── assumption-registry-build/  假设登记表构建：隐性假设显式化
│       └── use-cross-validation/       7 阶段交叉验证工作流
└── docs-sync/                    文档同步 Skill 合集（CLAUDE.md、output-style、statusline 收录与按作用域同步）
    └── skills/
        ├── claude-md-merge/     CLAUDE.md 内容同步（CLAUDE.md 收录与按作用域同步）
        ├── output-style-sync/   output-style 内容同步（output-style 收录与按作用域同步）
        └── statusline-sync/     statusline 脚本同步（statusline 收录、接线与验证）
```

## 安装

在 Claude Code 中注册并更新市场：

```bash
claude plugin marketplace add quest94/quest94-plugins
claude plugin marketplace update quest94-plugins
```

## 插件

### dev-workflow

日常开发工作流，包含提交前审查、提交信息生成、提交执行、push 与 PR 创建，以及把提交与推送串起来的提交流程调度。分支名经用户确认后执行。

Skill 细节以各 `SKILL.md` 为准；提交信息生成与执行遵循 [Conventional Commits 1.0.0](plugins/dev-workflow/skills/references/conventional-commits-1.0.0.md) 规范。

### cross-validation

Cross-verified Feature Development（交叉验证功能开发）工作流 Skill 合集：先建立假设登记表，再由冷上下文 reviewer 交叉验证。

### docs-sync

文档同步 Skill 合集：把收录的文档内容按作用域同步到目标仓库——各级 CLAUDE.md、output-style 文件、statusline 脚本收集。收录内容由人工维护于各 skill 的 `fragments/` 目录；各 skill 只读收录、按作用域合并同步（无冲突差异两边都保留，仅冲突部分两步询问由用户选择），仅用户手动调用，模型不自动触发。

三个 skill 的作用域映射、同步语义与执行细节以对应 `SKILL.md` 为准。

## 维护约定

- 不维护显式版本号：以 git commit 为版本事实来源，仓库内不写 `version` 字段；每次 commit 即一个版本，`git log` 即版本历史。
- Skill 改动后需执行 `claude plugin marketplace update quest94-plugins` 才生效。
- 提交信息遵循 Conventional Commits 1.0.0，破坏性变更必须标记并写清迁移方案。
- 插件描述双写：`marketplace.json` 与各插件 `.claude-plugin/plugin.json` 的 `description` 须逐字一致，每次增删 skill 或改插件定位后两处同步更新。
- 各 skill 自给自足：非必要不引用其它 skill 的条件/逻辑说明，只同步条件与逻辑本身；非必要也不必说明其它 skill 的依赖。
