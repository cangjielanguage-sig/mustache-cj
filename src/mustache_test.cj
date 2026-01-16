package mustache

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import std.deriving.Derive

@Test
class TemplateTest {
    @TestCase
    func testTemplate() {
        let t = Template("testTemplate")
        t.parse("some text {{foo}} here")
        let data = HashMap<String, String>(("foo", "bar"))
        let out = t.render(data)
        let expected = "some text bar here"
        if (out != expected) {
            @Fail("expected ${expected} got ${out}")
        }
    }

    @TestCase
    func testFalsyTemplate() {
        let t = Template("testFalsyTemplate")
        t.parse("some text {{^foo}}{{foo}}{{/foo}} {{bar}} here")
        let data = FalsyTemplateData(0, false)
        let out = t.render(data)
        let expected = "some text 0 false here"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }
}

@Derive[ToString]
class FalsyTemplateData <: MustacheComponent {
    FalsyTemplateData(let foo: Int64, let bar: Bool) {}
    public func mustache(): DataModel {
        return DataModelStruct().add(field<Int64>("foo", foo)).add(field<Bool>("bar", bar))
    }
}

// 中文测试数据类
class Tree <: MustacheComponent {
    Tree(let label: String, let children: Array<Tree>) {}
    public func mustache(): DataModel {
        return DataModelStruct().add(field("label", label)).add(field("children", children))
    }
}

@Test
class ChineseTest {
    @TestCase
    func testChineseCharacters() {
        // 测试中文字符渲染
        let t = Template("chinese_test")
        t.parse("你好，{{name}}！欢迎来到{{place}}。")
        let data = HashMap<String, String>(("name", "张三"), ("place", "仓颉编程语言"))
        let out = t.render(data)
        let expected = "你好，张三！欢迎来到仓颉编程语言。"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testChineseTree() {
        // 测试中文树形结构渲染
        let t = Template("chinese_tree")
        t.parse("{{#.}}{{label}}\n  {{#children}}{{>chinese_tree}}{{/children}} {{^children}}没有子级{{/children}} {{/.}}")

        let t1 = Template("chinese_index", partial(t))
        t1.parse("内容：{{label}}\n{{#children}}{{>chinese_tree}}{{/children}}")

        let data = Tree(
            "权限管理",
            [
                Tree("用户管理"),
                Tree(
                    "角色管理",
                    [Tree("分配角色"), Tree("导出角色")]
                )
            ]
        )
        let out = t1.render(data)

        // 验证输出包含关键中文字符
        if (!out.contains("权限管理")) {
            @Fail("output should contain '权限管理', got: ${out}")
        }
        if (!out.contains("用户管理")) {
            @Fail("output should contain '用户管理', got: ${out}")
        }
        if (!out.contains("角色管理")) {
            @Fail("output should contain '角色管理', got: ${out}")
        }
        if (!out.contains("分配角色")) {
            @Fail("output should contain '分配角色', got: ${out}")
        }
        if (!out.contains("导出角色")) {
            @Fail("output should contain '导出角色', got: ${out}")
        }
    }

    @TestCase
    func testChineseSection() {
        // 测试中文 section 和列表
        let t = Template("chinese_section")
        t.parse("水果列表：{{#items}}{{.}} {{/items}}")
        let data = HashMap<String, Array<String>>(("items", ["苹果", "香蕉", "橙子"]))
        let out = t.render(data)
        let expected = "水果列表：苹果 香蕉 橙子 "
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }
}
