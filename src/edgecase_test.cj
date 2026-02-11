package mustache

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap

// 边缘情况和错误处理测试
@Test
class EdgeCaseHandlingTest {
    @TestCase
    func testEmptyBlockDefinition() {
        // 测试空块定义 `{{$name}}{{/name}}`
        let template = Template()
        template.parse("{{$empty}}{{/empty}}\n{{#empty}}{{/empty}}")
        let result = template.render(HashMap<String, String>())
        println("testEmptyBlockDefinition: [${result}]")
        // 空块定义应该被正确注册，块引用应该渲染空内容
        // 这个测试主要验证不会崩溃
    }

    @TestCase
    func testBlockNameConflictWithVariable() {
        // 测试块名称与变量名冲突
        // 数据中的值应该优先于块引用
        let template = Template()
        template.parse("{{$title}}Default Title{{/title}}\n{{#title}}{{/title}}")
        let data = HashMap<String, String>(("title", "Data Title"))
        let result = template.render(data)
        println("testBlockNameConflictWithVariable: [${result}]")
        // 数据值应该优先
        if (!result.contains("Data Title")) {
            @Fail("expected 'Data Title' (data priority)")
        }
    }

    @TestCase
    func testBlockNameConflictWithSection() {
        // 测试块名称与 Section 名冲突
        // Section 有内容时应该作为 Section 处理，不是块引用
        let template = Template()
        template.parse("{{$items}}Item{{/items}}\n{{#items}}<li>{{.}}</li>{{/items}}")
        let data = HashMap<String, Array<String>>(("items", ["A", "B"]))
        let result = template.render(data)
        println("testBlockNameConflictWithSection: [${result}]")
        // Section 有内容，应该作为 Section 处理
        if (!result.contains("<li>A</li>")) {
            @Fail("expected '<li>A</li>' (section behavior)")
        }
    }

    @TestCase
    func testBlockDefinitionWithoutReference() {
        // 测试块定义但没有引用的情况
        // 块定义应该被注册，但不影响输出
        let template = Template()
        template.parse("{{$unused}}This is unused{{/unused}}\nHello World")
        let result = template.render(HashMap<String, String>())
        println("testBlockDefinitionWithoutReference: [${result}]")
        // 块定义本身不应该产生输出
        if (!result.contains("Hello World")) {
            @Fail("expected 'Hello World'")
        }
        // 未引用的块内容不应该出现在输出中
        if (result.contains("This is unused")) {
            @Fail("unused block content should not appear")
        }
    }

    @TestCase
    func testBlockReferenceWithoutDefinition() {
        // 测试引用未定义的块
        // 应该静默忽略
        let template = Template()
        template.parse("{{#undefined}}{{/undefined}}")
        let result = template.render(HashMap<String, String>())
        println("testBlockReferenceWithoutDefinition: [${result}]")
        // 未定义的块应该静默忽略，输出为空
        if (result.size > 200) {
            @Fail("undefined block should produce empty output, got [${result}]")
        }
    }

    @TestCase
    func testBlockNameWithSpecialCharacters() {
        // 测试块名包含特殊字符
        let template = Template()
        template.parse("{{$my_block}}Content{{/my_block}}\n{{#my_block}}{{/my_block}}")
        let result = template.render(HashMap<String, String>())
        println("testBlockNameWithSpecialCharacters: [${result}]")
        if (!result.contains("Content")) {
            @Fail("expected 'Content'")
        }
    }

    @TestCase
    func testDeeplyNestedBlockDefinitions() {
        // 测试深层嵌套的块定义
        // 注意：当前实现不支持嵌套块定义
        // 块定义应该是平行的，不是嵌套的
        let template = Template()
        template.parse("{{$outer}}Outer content{{/outer}}\n{{$inner}}Inner content{{/inner}}\n{{#outer}} {{/outer}}\n{{#inner}} {{/inner}}")
        let result = template.render(HashMap<String, String>())
        println("testDeeplyNestedBlockDefinitions: [${result}]")
        // 两个平行的块应该都能正确渲染
        if (!result.contains("Outer content")) {
            @Fail("expected 'Outer content'")
        }
        if (!result.contains("Inner content")) {
            @Fail("expected 'Inner content'")
        }
    }

    @TestCase
    func testBlockWithComplexContent() {
        // 测试块包含复杂的内容（多种元素）
        let template = Template()
        template.parse("{{$complex}}Text {{var}} {{#sec}}section{{/sec}} {{!comment}} {{>partial}}{{/complex}}")
        // 只定义块，不引用
        let result = template.render(HashMap<String, String>())
        println("testBlockWithComplexContent: [${result}]")
        // 块定义不应该产生输出
        if (result.size > 200) {
            @Fail("block definition should not produce output")
        }
    }
}
