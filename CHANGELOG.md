# 1.2.1
## Feature
- 实现 Lambda 函数支持（Go FuncMap 风格）
  - `withLambda()` 通过 `OptionFn` 注册到 Template
  - lambda 接收原始模板文本和 render 函数
  - 支持自定义分隔符、转义设置穿透
- 新增 `MustacheLambda` 类型和 `withLambda` 函数

## Test
- 新增 LambdaTest 类（10 个测试用例）

# 1.2.0
## Feature
- 实现 Lambda 函数支持（Go FuncMap 风格）
  - `withLambda()` 通过 `OptionFn` 注册到 Template
  - lambda 接收原始模板文本和 render 函数
  - 支持自定义分隔符、转义设置穿透
- 新增 `MustacheLambda` 类型和 `withLambda` 函数
## Feature
- 实现模板块 (Blocks) 功能
  - 块定义语法 `{{$name}}...{{/name}}`
  - 块引用语法 `{{#name}}...{{/name}}` (空内容时)
  - 块覆盖：后定义覆盖先定义
  - 数据优先于块引用
- 实现模板继承 (Template Inheritance) 功能
  - 父模板声明语法 `{{<parent}}...{{/parent}}`
  - 子模板覆盖父模板块
  - 单层继承支持
  - 块默认值
- 新增 Token 类型：BlockDef、BlockEnd、ParentTag
- 新增 Node 类型：BlockNode、ParentNode
- pendingOverrides 机制处理块覆盖优先级
- Partial 块隔离（Partial 内定义的块不影响主模板）
- extend.cj 中重导出所有公共类型，方便导入使用

## Test
- 新增 BlockTest 类（10个测试用例）
- 新增 ParentTest 类（8个测试用例）
- 新增 EdgeCaseTest 类（3个测试用例）
- 新增 IntegrationTest 类（9个测试用例）
- 新增 EdgeCaseHandlingTest 类（8个测试用例）
- 新增中文测试用例（ChineseTest 类）
- 总计 51 个测试用例全部通过

## Bugfix
- 修复 inverted section 处理空列表的逻辑
  - 空列表时，普通 section 不渲染内容（符合 Mustache 规范）
  - 空列表时，inverted section 应该渲染内容（符合 Mustache 规范）
- 修复中文报错的问题（lex.cj 重构优化）
- 更新 README.md

# 1.1.0
## Feature
- 接口`MustacheSerializable`替换为 `MustacheComponent`
- 方法`MustacheSerializable.serialize`替换为 `MustacheComponent.mustache`

## Bugfix
- 树递归渲染不了的问题

## Remove
- `MustacheSerializable`

# 1.0.0
初步实现了 mustache 模板引擎的功能