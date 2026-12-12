# 有限域契约验证

- 实现提交 `834b5b70264432317e92d9f31029bd9d2f3764f7`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为执行 https://www.w3.org/TR/xslt-10/ 的受限子集。支持一个根模板、无属性的字面结果元素、text、单层 for-each 绝对两段路径、value-of 取当前文本、直接子节点、属性或根路径。源文档限无命名空间，输出为转义片段并限制新增字节数。未覆盖嵌套循环、通用 XPath、外部文档及完整序列化。
- [独立判据及枚举](model.k) 生成 144 个观察值，期望为真的有 96 个，为假的有 48 个。
- 输入边界为六种节点数量、命中与未命中、四类文本和临界预算上下各一字节，检查顺序、转义、限额及失败不追加。另测真实样式表语法、属性与嵌套子节点、空文档、错配闭合、重复属性和重放。
- 契约文件 SHA-256 为 `792f6f45d2e73cc148f500a5c39bf5170271342db4fb039857b62d2f6b5b3416`。

## 结果

```text
states: 287 generated, 144 distinct, 0 left on queue, depth 2
actions (times enabled): Done=143 Evaluate=143
VERDICT: PASS
states: 289 generated, 145 distinct, 0 left on queue, depth 2
actions (times enabled): Done=144 Evaluate=144
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `if buf.len > budget` 改为 `if buf.len >= budget` 后，第 1 号观察值出现反例。预期 1，实际 0，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
