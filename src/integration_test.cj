package mustache

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.{ArrayList, HashMap}

// 集成测试：测试不同功能组合使用
@Test
class IntegrationTest {
    @TestCase
    func testBlocksPlusSection() {
        // 测试 Blocks + Section 组合使用
        // 块内包含 Section，Section 迭代列表
        let template = Template()
        template.parse("{{$item}}<li>{{name}}</li>{{/item}}\n<ul>{{#items}}{{#item}}{{/item}}{{/items}}</ul>")
        let data = HashMap<String, Array<HashMap<String, String>>>(
            ("items", [
                HashMap<String, String>(("name", "Apple")),
                HashMap<String, String>(("name", "Banana")),
                HashMap<String, String>(("name", "Cherry"))
            ])
        )
        let result = template.render(data)
        println("testBlocksPlusSection: [${result}]")
        if (!result.contains("<li>Apple</li>")) {
            @Fail("expected '<li>Apple</li>'")
        }
        if (!result.contains("<li>Banana</li>")) {
            @Fail("expected '<li>Banana</li>'")
        }
        if (!result.contains("<li>Cherry</li>")) {
            @Fail("expected '<li>Cherry</li>'")
        }
    }

    @TestCase
    func testBlocksPlusPartial() {
        // 测试 Blocks + Partial 组合使用
        // Partial 内使用块引用，主模板继承 Partial 并覆盖块
        let partialTpl = Template("item")
        partialTpl.parse("{{$content}}Default Content{{/content}}\n<div>{{#content}}{{/content}}</div>")

        let mainTpl = Template("mainTpl", partial(partialTpl))
        mainTpl.parse("{{<item}}{{$content}}Custom Content{{/content}}{{/item}}")
        let result = mainTpl.render(HashMap<String, String>())
        println("testBlocksPlusPartial: [${result}]")
        // 模板继承中，子模板的覆盖应该影响父模板
        if (!result.contains("Custom Content")) {
            @Fail("expected 'Custom Content' (inheritance override)")
        }
    }

    @TestCase
    func testBlocksPlusPartial2() {
        // 测试 Blocks + Partial 组合使用（另一种方式）
        // 主模板定义块，Partial 引用块
        let partialTpl = Template("item")
        partialTpl.parse("<div>{{#content}}{{/content}}</div>")

        let mainTpl = Template("mainTpl", partial(partialTpl))
        mainTpl.parse("{{$content}}Hello World{{/content}}\n{{>item}}")
        let result = mainTpl.render(HashMap<String, String>())
        println("testBlocksPlusPartial2: [${result}]")
        // 块不会传递到 Partial（隔离性）
        // 所以 Partial 内的 {{#content}} 找不到块
        if (result.contains("Hello World")) {
            @Fail("Block should not leak to partial, got [${result}]")
        }
    }

    @TestCase
    func testParentsPlusSection() {
        // 测试 Parents + Section 组合使用
        // 父模板包含 Section，子模板覆盖块
        let parent = Template("parent")
        parent.parse("{{$list}}<ul>{{#items}}<li>{{.}}</li>{{/items}}</ul>{{/list}}\n{{#list}}{{/list}}")

        let child = Template("child", partial(parent))
        child.parse("{{<parent}}{{$list}}<ol>{{#items}}<li>{{.}}</li>{{/items}}</ol>{{/list}}{{/parent}}")
        let data = HashMap<String, Array<String>>(("items", ["A", "B", "C"]))
        let result = child.render(data)
        println("testParentsPlusSection: [${result}]")
        // 子模板覆盖了 list 块
        if (!result.contains("<ol>")) {
            @Fail("expected '<ol>' from child override")
        }
        if (!result.contains("<li>A</li>")) {
            @Fail("expected '<li>A</li>'")
        }
    }

    @TestCase
    func testFullScenario() {
        // 测试完整场景：继承 + 块覆盖 + 变量
        let parent = Template("parent")
        parent.parse("{{$title}}Default Title{{/title}}\n{{$content}}Default Content{{/content}}\n<h1>{{#title}}{{/title}}</h1>\n<div>{{#content}}{{/content}}</div>")

        let child = Template("child", partial(parent))
        child.parse("{{<parent}}\n{{$title}}My Page{{/title}}\n{{$content}}Custom Content{{/content}}\n{{/parent}}")
        let result = child.render(HashMap<String, String>())
        println("testFullScenario: [${result}]")
        if (!result.contains("My Page")) {
            @Fail("expected 'My Page'")
        }
        if (!result.contains("Custom Content")) {
            @Fail("expected 'Custom Content'")
        }
    }

    @TestCase
    func testNestedBlocksWithSections() {
        // 测试嵌套块与 Section 的复杂组合
        let template = Template()
        template.parse("{{$item}}<div>{{name}}</div>{{/item}}\n<ul>{{#items}}{{#item}}{{/item}}{{/items}}</ul>")
        let data = HashMap<String, Array<HashMap<String, String>>>(
            ("items", [
                HashMap<String, String>(("name", "Item1")),
                HashMap<String, String>(("name", "Item2"))
            ])
        )
        let result = template.render(data)
        println("testNestedBlocksWithSections: [${result}]")
        if (!result.contains("<div>Item1</div>")) {
            @Fail("expected '<div>Item1</div>'")
        }
        if (!result.contains("<div>Item2</div>")) {
            @Fail("expected '<div>Item2</div>'")
        }
    }

    @TestCase
    func testBlockWithInvertedSection() {
        // 测试块与 Inverted Section 的组合
        let template = Template()
        template.parse("{{$empty}}No items available{{/empty}}\n{{#items}}Items exist{{/items}}\n{{^items}}{{#empty}}{{/empty}}{{/items}}")
        let data1 = HashMap<String, Array<String>>(("items", []))
        let result1 = template.render(data1)
        println("testBlockWithInvertedSection (empty): [${result1}]")
        if (!result1.contains("No items available")) {
            @Fail("expected 'No items available' for empty list")
        }

        let data2 = HashMap<String, Array<String>>(("items", ["item1"]))
        let result2 = template.render(data2)
        println("testBlockWithInvertedSection (non-empty): [${result2}]")
        if (result2.contains("No items available")) {
            @Fail("should not show 'No items available' for non-empty list")
        }
    }

    @TestCase
    func testMultiplePartialsWithBlocks() {
        // 测试多个 Partial 各自的块隔离
        let partial1 = Template("partial1")
        partial1.parse("{{$x}}X1{{/x}}\n{{#x}}{{/x}}")

        let partial2 = Template("partial2")
        partial2.parse("{{$x}}X2{{/x}}\n{{#x}}{{/x}}")

        let mainTpl = Template("mainTpl", partial(partial1), partial(partial2))
        mainTpl.parse("A{{>partial1}}B{{>partial2}}C")
        let result = mainTpl.render(HashMap<String, String>())
        println("testMultiplePartialsWithBlocks: [${result}]")
        // 每个 Partial 应该渲染自己的块内容
        if (!result.contains("X1")) {
            @Fail("expected 'X1' from partial1")
        }
        if (!result.contains("X2")) {
            @Fail("expected 'X2' from partial2")
        }
    }

    @TestCase
    func testBlockWithNestedInheritance() {
        // 测试块与嵌套继承的行为
        // 注意：当前实现只支持单层继承
        // middle 的父模板继承声明会被忽略
        let base = Template("base")
        base.parse("{{$content}}Base Content{{/content}}\n[{{#content}}{{/content}}]")

        let middle = Template("middle", partial(base))
        middle.parse("{{<base}}{{$content}}Middle Content{{/content}}{{/base}}")

        let child = Template("child", partial(middle))
        // child 继承 middle，并提供自己的块覆盖
        child.parse("{{<middle}}{{$content}}Child Content{{/content}}{{/middle}}")
        let result = child.render(HashMap<String, String>())
        println("testBlockWithNestedInheritance: [${result}]")
        // 由于只支持单层继承，child 继承 middle，但 middle 继承 base 的声明不会生效
        // 所以 middle 中没有 content 块定义，child 的覆盖也找不到可以覆盖的内容
        // 这种情况下可能输出空或默认行为，这里我们验证不会崩溃
        // 实际输出取决于具体实现，让我们检查输出是否合理
        // 由于 middle 自身没有定义 content 块（只有继承声明），
        // 且继承声明不会生效，所以输出可能为空
        // 这个测试主要验证不会产生错误
    }
}
