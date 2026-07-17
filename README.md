# mustache-cj
基于仓颉实现的mustache模板引擎

# 安装
>分支说明: master版本使用序列化来实现模板渲染的变量查找, 现在可以正常使用, 不支持模板的方法调用(mustache lambda), 无参调用可以在实现序列化接口时多添加字段并存放方法调用结果来实现。  
>reflect版本因为反射无法调用Collection<T>相关接口，而无法使用，仓颉可能会改反射，先留着。 

```toml
[dependencies]
mustache = "1.0.2" 
```
本分支适配仓颉1.0.0版本， 需要添加`stdx`依赖的环境变量 
```shell
# 需要换成自己的位置
export CANGJIE_STDX_PATH=${HOME}/.config/cjvs/stdx/1.0.0/linux_x86_64_llvm/dynamic/stdx
export LD_LIBRARY_PATH=$CANGJIE_STDX_PATH:$LD_LIBRARY_PATH

```

## 版本适配分支
 >master版本一般为最新的内测分支， 分支名对应仓颉历史版本

- master: 当前适配1.0.0
- 0.59.4
- 0.58.3
- 0.57.3


### 特性
- 完整支持 UTF-8 编码，包括中文等多字节字符
- 基于 `stdx.serialization.serialization` 实现类型安全的数据模型
- 静默忽略模式：变量不存在时不抛出异常（与 Go mustache 不同）

### 功能
> 没有实现[`mustache(5)`](https://mustache.github.io/mustache.5.html)的所有功能, 已实现的主要功能如下

- Variables
  - [x] Dotted Names: `{{user.name}}`
  - [x] Implicit Iterator: `{{.}}`
  - [x] Lambdas:  通过 `withLambda()` 注册, 见下方示例
- Sections
  - [x] List: `{{#list}}{{name}}{{/list}}`
  - [x] if: `{{#isTrue}}{{.}}{{/isTrue}}`
  - [x] Non-Empty Lists: `{{#repo}}<b>{{name}}</b>{{/repo}}`
  - [x] Inverted Sections: `{{^repo}}No content{{/repo}}`
  - [x] Lambdas: 通过 `withLambda()` 注册
  - [x] Non-False Values: 所有非 false、null、空列表、空字符串的值都被视为 true
- [x] Comments: `{{! this is Comments}}`
- [x] Partials: `{{> header}}`
  - [ ] Dynamic Names
- [x] Blocks: `{{$title}}Default Title{{/title}}` - 块定义和引用
- [x] Parents: `{{<parent}}...{{/parent}}` - 模板继承
- [x] Set Delimiter: `{{=<% %>=}} print: <% name %>` or `Template(name: String, delimiters("<%", "%>"))`
 

### 使用
如果是自定义类型的话需要实现`MustacheComponent`接口, 自带的类型已经用扩展功能实现过了。

`MustacheComponent`接口
```cj
public interface MustacheComponent {
    func mustache(): DataModel
}
```


自定义类型示例: 
```cj
import mustache.*
class MyData <: MustacheComponent {
    MyData(let string: String) {}
    public func mustache(): DataModel {
        return DataModelStruct().add(field<String>("string", string))
    }
}
```

渲染模板
```cj
import mustache.*

main(): Int64 {
    let t = Template("tpl_name")
    t.parse("some text {{foo}} here")
    let data = HashMap<String, String>(
        ("foo", "bar")
    )
    let out = t.render(data)
    println(out)
    // some text bar here
    return 0
}
```

使用类渲染模板:
```cj
import mustache.*
import std.collection.HashMap
import serialization.serialization.*

class TestData <: MustacheComponent {
    TestData(let integer: Int64, let string: String, let boolean: Bool, let map: HashMap<String, String>, let list:Array<Int64>) {}
    public func mustache(): DataModel {
        return DataModelStruct()
            .add(field<Int64>("integer", integer))
            .add(field<String>("string", string))
            .add(field<Bool>("boolean", boolean))
            .add(field<HashMap<String, String>>("map", map))
            .add(field<Array<Int64>>("list", list))
    }
}
main() {
    let t = Template("tpl_name")
    t.parse("integer:\t{{integer}}\nstring:\t{{string}}\nboolean:\t{{boolean}}\nmap.in:\t{{map.in}}\nlist:\t{{^list}}{{.}}{{/list}}")
    let data = TestData(123, "abc", true, HashMap<String, String>(("in", "I'm nested!")), 1,2,3)
    let out = t.render(data)
    println(out)
    // integer:        123
    // string: abc
    // boolean:        true
    // map.in: I&apos;m nested!
    // list:   123
}
```

引用模板
```cj
main() {
    println("Partials:")
    let t1 = Template("text")
    t1.parse("from partial")
    let t2 = Template("index", partial(t1))
    t2.parse("{{>text}}")
    let out = t2.render(1)
    println(out) // from partial
}
```

块定义和引用
```cj
main() {
    println("Blocks:")
    let t = Template("blocks")
    // 定义块 {{$greeting}}Hello, {{name}}!{{/greeting}}
    // 引用块 {{#greeting}}{{/greeting}}
    t.parse("{{$greeting}}Hello, {{name}}!{{/greeting}}\n{{#greeting}}{{/greeting}}")
    let data = HashMap<String, String>(("name", "World"))
    let out = t.render(data)
    println(out) // Hello, World!
}
```

模板继承
```cj
main() {
    println("Parents:")
    // 父模板
    let parent = Template("parent")
    parent.parse("{{$content}}Default Content{{/content}}\n<div>{{#content}}{{/content}}</div>")

    // 子模板，覆盖 content 块
    let child = Template("child", partial(parent))
    child.parse("{{<parent}}{{$content}}Custom Content{{/content}}{{/parent}}")

    let out = child.render(HashMap<String, String>())
    println(out) // <div>Custom Content</div>
}
```

Lambda 函数
```cj
main() {
    println("Lambda:")
    let t = Template("tpl",
        withLambda("bold", { text, render =>
            "<b>" + render(text) + "</b>"
        })
    )
    t.parse("{{#bold}}Hello {{name}}!{{/bold}}")
    let data = HashMap<String, String>(("name", "World"))
    let out = t.render(data)
    println(out) // <b>Hello World!</b>
}
```

### api
- `Template()`: 实例化一个模板
- `Template(name: String, options: Array<OptionFn>)`: 自定义名称和变量标记
  - `public func parse(input: InputStream): Unit`: 从流加载模板
  - `public func parse(content: String): Unit`: 从字符串加载模板
  - `public func parse(bs: Array<Byte>): Unit`: 从字节数组加载模板
  - `public func render<T>(w: OutputStream, context: Array<T>): Unit where T <: MustacheComponent`: 渲染模板到输出流
  - `public func render<T>(context: Array<T>): String where T <: MustacheComponent`: 渲染模板为字符串
  - `public func renderBytes<T>(context: Array<T>): Array<Byte> where T <: MustacheComponent`: 渲染模板到字节数组
- `OptionFn(t:Template):Unit`: 设置引擎参数， 有以下lambda
    - `delimiters("{{", "}}")`: 设置变量标记
    - `partial(t:Template)`:  设置模板， 以便引用模板
    - `enableErrors()`： 启用错误， 找不到变量时会抛出异常
    - `silentMiss()`： 禁用错误， 找不到变量时不处理
    - `disableEscape()`： 禁用转义， 比如在生成xml标签时用
    - `Template(name: String, delimiters("{{", "}}"), partial(t:Template), partial(t:Template))`: 可以多个一起设置
