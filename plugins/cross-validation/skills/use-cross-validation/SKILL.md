---
name: use-cross-validation
description: 交叉验证工作流——高风险特性开发的 7 阶段完整路径，含 Assumption Registry、Assumption Spike 与 Cold-Context Review
---

# 交叉验证工作流

高风险特性的 7 阶段完整路径。每一阶段有明确的输入、产出和 Gate 条件（阶段验证通过的条件）。

## 什么程度的改动值得跑完整 7 阶段

| 改动类型 | 工作流 |
| --- | --- |
| 核心状态机、幂等逻辑、支付链路、权限检查 | 完整 7 阶段 |
| 新接口（不涉及现有状态机）、配置项修改 | Phase 1+4（快速版：风险评估 + cold review） |
| 重命名、日志、注释、测试用例补充 | 只做普通 code review（双 agent 模式） |
| 无法明确归类的（如局部 bug 修复、混合改动） | 按「值得跑完整 7 阶段」处理（保守路由） |

## Phase 1：需求分析 & 风险评估

- **核心产出**：Assumption Registry v1、风险矩阵
- **Gate 条件**：所有"高风险假设"显式登记后才进 Phase 2

对应 skill：`assumption-registry-build`

读原始需求和相关代码，产出 Assumption Registry 初版，把隐性假设显式化。

## Phase 2：设计草案

- **核心产出**：设计文档 v1、接口合约
- **Gate 条件**：至少 1 次 Assumption Spike 后才进 Phase 3（Phase 2 的 Spike 针对 Phase 1 识别的高风险假设）

根据 Phase 1 产出写出设计文档。设计文档是给人看的，也是给 Phase 4 以外的 reviewer 看的——但不会给 cold-context reviewer 看。

> **Assumption Spike（假设验证探针）**：指为了验证项目中某个高风险、高不确定性的致命假设（Killer Assumption）是否成立，而进行的小规模、一次性调研或实验。

## Phase 3：初稿实现

- **核心产出**：代码 + 基础单测
- **Gate 条件**：单测覆盖核心路径 + Assumption Registry 更新

按设计文档编写代码和单测。

**Phase 3→4 Gate**：进入 cold-context review 前：

- **逐条检查**：确认 Assumption Registry 中每条假设的验证状态。
- **"待验证"的高风险假设必须在这里做 Spike**：写一段探针代码跑一下，或直接去读依赖服务的源码，或去找依赖方确认。
- **清零条件**：只有把"高风险待验证"的假设数量清零，才能进 Phase 4。Phase 2 的 Spike 结果登记入 Assumption Registry，按 Registry 清零口径判定。

这是把"我认为"变成"我验证了"的过程：只有在这个 Gate 前验证完，Phase 4 的发现才真正有意义。

## Phase 4：Cold-Context Review

- **核心产出**：Cold Review Report
- **Gate 条件**：Critical 级发现 = 0 才进 Phase 5；Major/Minor 级发现循环回 Phase 3

发现分级统一为 **Critical / Major / Minor** 三级，Phase 4 Gate 按同一分级判定。

这一步的关键：给 cold-context reviewer 的是代码文件，不是设计文档。

**快速版 Phase 4 输入**：快速版跳过 Phase 2/3，无代码产出——以改动文件清单 + 相关代码文件（用户提供或按改动定位）为准；快速版同样适用 Phase 4 Gate 与收尾动作。

Phase 4 发现的问题如果是"设计层面的"，会触发 **Abort**——回到 Phase 2 重新设计，而不是打补丁。

> Abort 是安全阀，不是失败——当 Phase 4 发现设计层面的假设被证伪，重来比打补丁代价更低、风险更小；怕重来才是真正的风险。

reviewer 看到的是代码（设计的产出物），而不是"设计文档 + 设计思路"，所以 reviewer 会自然地质疑那些没有验证的假设。

**收尾动作**（决策序）：

- **根因分析**：cold-context reviewer 找到的 bug，分析根因。
- **影响分析**：根因是某个假设被证伪时，在 Assumption Registry 里标"被证伪 ⚠️"，并分析影响范围——这决定走修复（Phase 5）还是 Abort（回 Phase 2）。
- **选择 Patch 还是重新设计**：在影响分析选定「修复」后，判断这个 patch 能不能真正解决问题、是否又引入新的假设——没有信心给出"yes"就 Abort（回 Phase 2 重新设计）。

**发现分级与 Abort 映射**（按序判定，命中即停）：

1. 设计层面的发现 → Abort 回 Phase 2，无论级别；
2. 非设计层面的发现：Critical 级 → Abort 回 Phase 2；Major/Minor 级 → 循环回 Phase 3；
3. 影响分析选定「修复」后，patch 无法给出「yes」→ Abort 回 Phase 2。

Abort 回 Phase 2 重新设计时，Phase 1 的 Assumption Registry 保留（已验证/被证伪条目不重做），Phase 2 Gate 的 Spike 计数重新起算。

subagent：`cold-context-reviewer`

调用示例：

```
请用 cold-context-reviewer subagent 审查以下文件：
- services/order/src/main/java/OrderChangeService.java
- services/order/src/main/java/IdempotencyKeyGenerator.java
- services/order/src/test/java/OrderChangeServiceTest.java

不要读取 design.md 或任何文档文件。
```

## Phase 5：修复 & 回归

- **核心产出**：修复代码 + 完整测试
- **Gate 条件**：所有 Critical 和 Major 发现关闭

Phase 5 修复如果暴露了新的假设，会触发 Assumption Registry 更新，再过一次 Phase 4；修复后重过 Phase 4 Gate 同样按分级映射处置（再发现 Critical → Abort）。

集成测试全部通过后，进 Phase 6 验收。

## Phase 6：集成验证

- **核心产出**：集成测试结果
- **Gate 条件**：端到端路径验证通过

执行动作：运行集成测试、记录测试结果，产出 cross-verified 结论。

## Phase 7：Skill 沉淀

- **核心产出**：cross-verified Skill 更新
- **Gate 条件**：本次实战的决策点和 Assumption Spike 方法都已登记

Phase 7 产出三件事：

1. **Assumption Spike 方法登记**：把这次 Spike 的查验方式加进被验证 skill 的 reference 文件（按被验证 skill 的引用约定），下次遇到类似假设时，有现成的查验路径。
2. **决策点登记**：本次实战的关键决策点登记入被验证 skill 的对应章节。
3. **Abort 决策记录**：这次 Abort 的触发信号是什么（XXX 假设被证伪 + 修复代价分析）、最后选择重来而不是打补丁的理由——用 ADR 格式记录，下次类似决策时可以参考。
