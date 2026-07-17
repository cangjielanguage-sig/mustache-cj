package mustache

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import std.io.ByteBuffer

@Test
class LambdaTest {
    @TestCase
    func testSectionLambda() {
        let t = Template("test",
            withLambda("bold", { text, render =>
                "<b>" + render(text) + "</b>"
            })
        )
        t.parse("{{#bold}}Hello {{name}}!{{/bold}}")
        let data = HashMap<String, String>(("name", "World"))
        let out = t.render(data)
        let expected = "<b>Hello World!</b>"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testLambdaWithVariableInside() {
        let t = Template("test",
            withLambda("link", { text, render =>
                "<a href=\"" + render(text) + "\">link</a>"
            })
        )
        t.parse("{{#link}}{{url}}{{/link}}")
        let data = HashMap<String, String>(("url", "https://example.com"))
        let out = t.render(data)
        let expected = "<a href=\"https://example.com\">link</a>"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testLambdaWrapsContent() {
        let t = Template("test",
            withLambda("wrapper", { text, render =>
                "<div>" + render(text) + "</div>"
            })
        )
        t.parse("{{#wrapper}}hello {{name}}{{/wrapper}}")
        let data = HashMap<String, String>(("name", "world"))
        let out = t.render(data)
        let expected = "<div>hello world</div>"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testLambdaInvertedSection() {
        let t = Template("test",
            withLambda("bold", { text, render =>
                "<b>" + render(text) + "</b>"
            })
        )
        t.parse("{{^bold}}should not render{{/bold}}")
        let data = HashMap<String, String>()
        let out = t.render(data)
        let expected = ""
        if (out != expected) {
            @Fail("expected empty string, got [${out}]")
        }
    }

    @TestCase
    func testLambdaWithDataFallback() {
        // lambda 注册但数据中有同名字段 → lambda 优先
        let t = Template("test",
            withLambda("title", { text, render =>
                "<title>" + render(text) + "</title>"
            })
        )
        t.parse("{{#title}}Hello{{/title}}")
        let data = HashMap<String, String>(("title", "DataTitle"))
        let out = t.render(data)
        // lambda 应该优先于数据
        let expected = "<title>Hello</title>"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testLambdaWithComplexContent() {
        let t = Template("test",
            withLambda("wrapper", { text, render =>
                "<div>" + render(text) + "</div>"
            })
        )
        t.parse("{{#wrapper}}<p>{{content}}</p>{{/wrapper}}")
        let data = HashMap<String, String>(("content", "text"))
        let out = t.render(data)
        let expected = "<div><p>text</p></div>"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testLambdaRenderFnPreservesDelimiters() {
        let t = Template("test",
            withLambda("bold", { text, render =>
                "*" + render(text) + "*"
            })
        )
        // 自定义分隔符
        t.parse("{{#bold}}hello {{name}}{{/bold}}")
        let data = HashMap<String, String>(("name", "world"))
        let out = t.render(data)
        let expected = "*hello world*"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testLambdaPreservesEscapeSetting() {
        let t = Template("test",
            withLambda("bold", { text, render =>
                render(text)
            })
        )
        t.parse("{{#bold}}<hello>{{/bold}}")
        let data = HashMap<String, String>()
        let out = t.render(data)
        // 静态文本不会被转义，只有 {{var}} 才会被转义
        let expected = "<hello>"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testLambdaEscapesVariable() {
        let t = Template("test",
            withLambda("bold", { text, render =>
                render(text)
            })
        )
        t.parse("{{#bold}}{{content}}{{/bold}}")
        let data = HashMap<String, String>(("content", "<hello>"))
        let out = t.render(data)
        // {{content}} 应该被转义
        let expected = "&lt;hello&gt;"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }

    @TestCase
    func testLambdaWithoutLambdaRegistered() {
        // 没有注册 lambda 时走正常 section 逻辑
        let t = Template("test")
        t.parse("{{#title}}{{.}}{{/title}}")
        let data = HashMap<String, String>(("title", "hello"))
        let out = t.render(data)
        let expected = "hello"
        if (out != expected) {
            @Fail("expected [${expected}] got [${out}]")
        }
    }
}
