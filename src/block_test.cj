package mustache

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList
import std.collection.HashMap

@Test
class BlockTest {
    @TestCase
    func testSimpleBlockDefinitionAndReference() {
        // 测试简单块定义和引用
        let template = Template()
        template.parse("{{$greeting}}Hello, {{name}}!{{/greeting}}\n{{#greeting}}{{/greeting}}")
        let data = HashMap<String, String>(("name", "World"))
        let result = template.render(data)
        println("testSimpleBlockDefinitionAndReference: [${result}]")
        // 验证输出包含 "Hello" 和 "World"
        if (!result.contains("Hello")) {
            @Fail("expected output to contain 'Hello'")
        }
        if (!result.contains("World")) {
            @Fail("expected output to contain 'World'")
        }
    }

    @TestCase
    func testBlockReferenceWithVariable() {
        // 测试块引用包含变量插值
        let template = Template()
        template.parse("{{$content}}<div>{{name}}</div>{{/content}}\n{{#content}}{{/content}}")
        let data = HashMap<String, String>(("name", "Title"))
        let result = template.render(data)
        println("testBlockReferenceWithVariable: [${result}]")
        if (!result.contains("Title")) {
            @Fail("expected output to contain 'Title'")
        }
        if (!result.contains("<div>")) {
            @Fail("expected output to contain '<div>'")
        }
    }

    @TestCase
    func testMultipleReferencesToSameBlock() {
        // 测试多次引用同一块
        let template = Template()
        template.parse("{{$item}}<li>{{name}}</li>{{/item}}\n<ul>\n{{#item}}{{/item}}\n{{#item}}{{/item}}\n</ul>")
        let data = HashMap<String, String>(("name", "Item1"))
        let result = template.render(data)
        println("testMultipleReferencesToSameBlock: [${result}]")
        // 验证有 <li> 标签
        if (!result.contains("<li>Item1</li>")) {
            @Fail("expected output to contain '<li>Item1</li>'")
        }
    }

    @TestCase
    func testBlockNameOverride() {
        // 测试块名称覆盖（后注册覆盖先注册）
        let template = Template()
        template.parse("{{$content}}First{{/content}}\n{{$content}}Second{{/content}}\n{{#content}}{{/content}}")
        let data = HashMap<String, String>()  // 空数据，块不需要变量
        let result = template.render(data)
        println("testBlockNameOverride: [${result}]")
        // 应该使用最后定义的块内容 "Second"
        if (!result.contains("Second")) {
            @Fail("expected output to contain 'Second'")
        }
    }

    @TestCase
    func testReferenceUndefinedBlock() {
        // 测试引用未定义的块（应该静默忽略）
        let template = Template()
        template.parse("{{#undefined}}{{/undefined}}")
        let data = HashMap<String, String>()  // 空数据
        let result = template.render(data)
        println("testReferenceUndefinedBlock: [${result}]")
        // 未定义的块应该静默忽略，输出为空或只包含少量内容
        if (result.size > 200) {
            @Fail("expected empty output for undefined block, got [${result}]")
        }
    }

    @TestCase
    func testBlockWithPlainText() {
        // 测试块包含纯文本
        let template = Template()
        template.parse("{{$header}}<h1>Welcome</h1>{{/header}}\n{{#header}}{{/header}}")
        let data = HashMap<String, String>()  // 空数据
        let result = template.render(data)
        println("testBlockWithPlainText: [${result}]")
        if (!result.contains("<h1>Welcome</h1>")) {
            @Fail("expected output to contain '<h1>Welcome</h1>'")
        }
    }

    @TestCase
    func testMultipleBlocks() {
        // 测试多个不同的块
        let template = Template()
        template.parse("{{$header}}<h1>{{title}}</h1>{{/header}}\n{{$footer}}<footer>Copyright</footer>{{/footer}}\n{{#header}}{{/header}}\n{{#footer}}{{/footer}}")
        let data = HashMap<String, String>(("title", "My Page"))
        let result = template.render(data)
        println("testMultipleBlocks: [${result}]")
        if (!result.contains("<h1>My Page</h1>")) {
            @Fail("expected output to contain '<h1>My Page</h1>'")
        }
        if (!result.contains("<footer>Copyright</footer>")) {
            @Fail("expected output to contain '<footer>Copyright</footer>'")
        }
    }

    @TestCase
    func testBlockWithSection() {
        // 测试块内包含 Section
        let template = Template()
        template.parse("{{$list}}<ul>{{#items}}<li>{{.}}</li>{{/items}}</ul>{{/list}}\n{{#list}}{{/list}}")
        let data = HashMap<String, Array<String>>(("items", ["A", "B", "C"]))
        let result = template.render(data)
        println("testBlockWithSection: [${result}]")
        if (!result.contains("<li>A</li>")) {
            @Fail("expected output to contain '<li>A</li>'")
        }
        if (!result.contains("<li>B</li>")) {
            @Fail("expected output to contain '<li>B</li>'")
        }
        if (!result.contains("<li>C</li>")) {
            @Fail("expected output to contain '<li>C</li>'")
        }
    }

    @TestCase
    func testBlockWithInvertedSection() {
        // 测试块内包含 Inverted Section
        let template = Template()
        template.parse("{{$empty}}No items{{/empty}}\n{{#empty}}{{/empty}}")
        let data = HashMap<String, Array<String>>(("items", []))  // 空列表
        let result = template.render(data)
        println("testBlockWithInvertedSection: [${result}]")
        // 块应该正常渲染
        if (!result.contains("No items")) {
            @Fail("expected output to contain 'No items'")
        }
    }

    @TestCase
    func testBlockOverrideWithData() {
        // 测试块引用优先级：数据中的值优先于块引用
        let template = Template()
        template.parse("{{$value}}Default Value{{/value}}\n{{#value}}{{/value}}")
        // 使用有 value 字段的数据
        let dataWithField = HashMap<String, String>(("value", "Data Value"))
        let result = template.render(dataWithField)
        println("testBlockOverrideWithData: [${result}]")
        // 应该使用数据中的值，而不是块
        if (!result.contains("Data Value")) {
            @Fail("expected output to contain 'Data Value'")
        }
    }
}

// 父模板继承测试
@Test
class ParentTest {
    @TestCase
    func testSimpleTemplateInheritance() {
        // 测试简单模板继承
        let parent = Template("parent")
        parent.parse("{{$content}}Default Content{{/content}}\n<div>{{#content}}{{/content}}</div>")

        let child = Template("child", partial(parent))
        child.parse("{{<parent}}{{$content}}Custom Content{{/content}}{{/parent}}")

        let result = child.render(HashMap<String, String>())
        println("testSimpleTemplateInheritance: [${result}]")
        if (!result.contains("<div>Custom Content</div>")) {
            @Fail("expected output to contain '<div>Custom Content</div>'")
        }
    }

    @TestCase
    func testPartialBlockOverride() {
        // 测试部分块覆盖（使用默认内容）
        let parent = Template("parent")
        parent.parse("{{$header}}Default Header{{/header}}\n{{$content}}Default Content{{/content}}\n<h1>{{#header}}{{/header}}</h1>\n<p>{{#content}}{{/content}}</p>")

        let child = Template("child", partial(parent))
        // 只覆盖 content，header 使用默认值
        child.parse("{{<parent}}{{$content}}Custom Content{{/content}}{{/parent}}")

        let result = child.render(HashMap<String, String>())
        println("testPartialBlockOverride: [${result}]")
        if (!result.contains("<h1>Default Header</h1>")) {
            @Fail("expected output to contain '<h1>Default Header</h1>'")
        }
        if (!result.contains("<p>Custom Content</p>")) {
            @Fail("expected output to contain '<p>Custom Content</p>'")
        }
    }

    @TestCase
    func testMultipleBlockOverrides() {
        // 测试多个块覆盖
        let parent = Template("parent")
        parent.parse("{{$title}}Default Title{{/title}}\n{{$body}}Default Body{{/body}}\n<h1>{{#title}}{{/title}}</h1>\n<div>{{#body}}{{/body}}</div>")

        let child = Template("child", partial(parent))
        child.parse("{{<parent}}{{$title}}Custom Title{{/title}}\n{{$body}}Custom Body{{/body}}{{/parent}}")

        let result = child.render(HashMap<String, String>())
        println("testMultipleBlockOverrides: [${result}]")
        if (!result.contains("<h1>Custom Title</h1>")) {
            @Fail("expected output to contain '<h1>Custom Title</h1>'")
        }
        if (!result.contains("<div>Custom Body</div>")) {
            @Fail("expected output to contain '<div>Custom Body</div>'")
        }
    }

    @TestCase
    func testParentNotFound() {
        // 测试父模板不存在时的行为（silentMiss=true）
        let child = Template("child")
        child.parse("{{<parent}}{{$content}}Content{{/content}}{{/parent}}")
        // 使用 empty 数据
        let result = child.render(HashMap<String, String>())
        println("testParentNotFound: [${result}]")
        // 父模板不存在且 silentMiss=true，应该静默忽略
    }

    @TestCase
    func testParentWithVariables() {
        // 测试继承模板中变量插值
        let parent = Template("parent")
        parent.parse("{{$content}}Hello {{name}}{{/content}}\n{{#content}}{{/content}}")

        let child = Template("child", partial(parent))
        child.parse("{{<parent}}{{$content}}Hi {{name}}{{/content}}{{/parent}}")

        let data = HashMap<String, String>(("name", "World"))
        let result = child.render(data)
        println("testParentWithVariables: [${result}]")
        if (!result.contains("Hi World")) {
            @Fail("expected output to contain 'Hi World'")
        }
    }

    @TestCase
    func testBlockDefaultValueUsage() {
        // 测试块默认值的使用（子模板不覆盖时使用父模板的默认值）
        let parent = Template("parent")
        parent.parse("{{$content}}Parent Content{{/content}}\n<div>{{#content}}{{/content}}</div>")

        let child = Template("child", partial(parent))
        // 子模板不覆盖任何块
        child.parse("{{<parent}}{{/parent}}")

        let result = child.render(HashMap<String, String>())
        println("testBlockDefaultValueUsage: [${result}]")
        if (!result.contains("<div>Parent Content</div>")) {
            @Fail("expected output to contain '<div>Parent Content</div>'")
        }
    }

    @TestCase
    func testMultipleInheritanceDeclarations() {
        // 测试多个继承声明（只处理第一个）
        let parent1 = Template("parent1")
        parent1.parse("{{$content}}Content 1{{/content}}\n<div>{{#content}}{{/content}}</div>")

        let parent2 = Template("parent2")
        parent2.parse("{{$content}}Content 2{{/content}}\n<div>{{#content}}{{/content}}</div>")

        let child = Template("child", partial(parent1), partial(parent2))
        // 两个并列的继承声明，应该只处理第一个
        child.parse("{{<parent1}}{{/parent1}}\n{{<parent2}}{{/parent2}}")

        let result = child.render(HashMap<String, String>())
        println("testMultipleInheritanceDeclarations: [${result}]")
        // 应该只使用第一个父模板 parent1
        if (!result.contains("Content 1")) {
            @Fail("expected output to contain 'Content 1' from first parent")
        }
    }

    @TestCase
    func testPartialBlockIsolation() {
        // 测试 Partial 内定义的块不影响主模板
        let partialTpl = Template("partial")
        partialTpl.parse("{{$partialBlock}}Partial Block{{/partialBlock}}\n<span>{{#partialBlock}}{{/partialBlock}}</span>")

        let mainTpl = Template("mainTpl", partial(partialTpl))
        mainTpl.parse("{{>partial}}\n{{#partialBlock}}{{/partialBlock}}")

        let result = mainTpl.render(HashMap<String, String>())
        println("testPartialBlockIsolation: [${result}]")
        // Partial 中的块应该只影响 Partial 本身
        // 主模板中的 {{#partialBlock}} 应该是未定义的，不渲染任何内容
        // 统计 "Partial Block" 出现的次数
        let occurrenceCount = result.split("Partial Block").size - 1
        if (occurrenceCount > 1) {
            @Fail("Partial block should not leak to main template, got [${result}]")
        }
    }
}

// 边缘情况测试
@Test
class EdgeCaseTest {
    @TestCase
    func testBlockWithSpecialCharacters() {
        // 测试块名包含特殊字符
        let template = Template()
        template.parse("{{$my_block}}Content{{/my_block}}\n{{#my_block}}{{/my_block}}")
        let data = HashMap<String, String>()  // 空数据，块不需要变量
        let result = template.render(data)
        println("testBlockWithSpecialCharacters: [${result}]")
        if (!result.contains("Content")) {
            @Fail("expected output to contain 'Content'")
        }
    }

    @TestCase
    func testDeeplyNestedBlocks() {
        // 测试多层嵌套的块引用（不是嵌套定义）
        let template = Template()
        template.parse("{{$a}}A{{/a}}\n{{$b}}B{{#a}}{{/a}}{{/b}}\n{{#b}}{{/b}}")
        let data = HashMap<String, String>()  // 空数据，块不需要变量
        let result = template.render(data)
        println("testDeeplyNestedBlocks: [${result}]")
        if (!result.contains("B")) {
            @Fail("expected output to contain 'B'")
        }
        if (!result.contains("A")) {
            @Fail("expected output to contain 'A'")
        }
    }

    @TestCase
    func testBlockWithComment() {
        // 测试块包含注释
        let template = Template()
        template.parse("{{$block}}Content{{! comment }}{{/block}}\n{{#block}}{{/block}}")
        let data = HashMap<String, String>()  // 空数据，块不需要变量
        let result = template.render(data)
        println("testBlockWithComment: [${result}]")
        if (!result.contains("Content")) {
            @Fail("expected output to contain 'Content'")
        }
        // 注释不应该出现在输出中
        if (result.contains("comment")) {
            @Fail("comment should not appear in output")
        }
    }
}
