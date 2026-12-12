# k-doc-xslt

K0248 · 样式转换 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

执行 https://www.w3.org/TR/xslt-10/ 的受限子集。支持一个根模板、无属性的字面结果元素、text、单层 for-each 绝对两段路径、value-of 取当前文本、直接子节点、属性或根路径。源文档限无命名空间，输出为转义片段并限制新增字节数。未覆盖嵌套循环、通用 XPath、外部文档及完整序列化。

## 使用与验证

在消费项目运行 `k add kense-labs/k-doc-xslt` 和 `k lock`，然后在源码中使用 `import doc_xslt;`。

[实现](doc_xslt.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

六种节点数量、命中与未命中、四类文本和临界预算上下各一字节，检查顺序、转义、限额及失败不追加。另测真实样式表语法、属性与嵌套子节点、空文档、错配闭合、重复属性和重放。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
