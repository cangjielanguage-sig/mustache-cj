package mustache

import std.collection.{ArrayList, HashMap}
import std.io.{InputStream, StringReader, OutputStream, ByteBuffer, StringWriter}
import stdx.encoding.json.*

interface Node <: ToString {
    func render(t: Template, w: Writer, c: Array<DataModel>): Unit
}

public interface MustacheComponent {
    func mustache(): DataModel
}

public class MustacheException <: Exception {
    init(message: String) {
        super(message)
    }
}

class TextNode <: Node {
    TextNode(let text: String) {
    }
    public func render(_: Template, w: Writer, _: Array<DataModel>): Unit {
        for (r in this.text.toRuneArray()) {
            if (r.isAsciiWhiteSpace()) {
                w.text()
            }
            w.write(r)
        }
    }
    public func toString(): String {
        return "[text: ${text}]"
    }
}

class VarNode <: Node & ToString {
    VarNode(let name: String, let escape: Bool) {}
    public func render(t: Template, w: Writer, c: Array<DataModel>): Unit {
        w.text()
        let v = lookup(this.name, c)
        if (let Some(dm) <- v) {
            let text = dmToString(dm)
            if (t.escape && this.escape) {
                w.write(escapeFn(text))
            } else {
                w.write(text)
            }
            return
        }
        throw MustacheException("failed to lookup ${name}")
    }
    public func toString(): String {
        return "[var: ${this.name} escaped: ${this.escape}]"
    }
}

class SectionNode <: Node & ToString {
    SectionNode(let name: String, let inverted: Bool, let elems: ArrayList<Node>,
                 let rawContent: String) {
    }
    public func render(t: Template, w: Writer, c: Array<DataModel>): Unit {
        w.tag()

        // 优先检查是否有注册的 lambda
        if (let Some(lambda) <- t.lambdas.get(this.name)) {
            if (!this.inverted) {
                let renderFn = { text: String =>
                    let tmp = Template("__lambda_render__")
                    tmp.startDelim = t.startDelim
                    tmp.endDelim = t.endDelim
                    tmp.parse(text)
                    tmp.silentMiss = t.silentMiss
                    tmp.escape = t.escape
                    tmp.partials = t.partials
                    var buf = ByteBuffer()
                    let rw = Writer(buf)
                    tmp.render(rw, c)
                    String.fromUtf8(buf.bytes())
                }
                let result = lambda(this.rawContent, renderFn)
                w.write(result.toArray())
            }
            w.tag()
            return
        }

        let elemFn = {
            v: Array<DataModel> =>
                let l = ArrayList<DataModel>()
                l.add(all: v)
                l.add(all: c)
                let ctx = l.toArray()
                for (elem in elems) {
                    elem.render(t, w, ctx)
                }
        }
        let v = lookup(this.name, c)
        let truthv = truth(v)
        if (truthv != this.inverted) {
            if (let Some(dm) <- v) {
                match (dm) {
                    case vv: DataModelSeq =>
                        if (vv.getItems().size > 0) {
                            for (item in vv.getItems()) {
                                elemFn(item)
                            }
                        } else {
                            // 空列表：普通 section 不渲染，inverted section 渲染
                            if (this.inverted) {
                                elemFn()
                            }
                        }
                    case _ => elemFn(dm)
                }
                w.tag()
                return
            }
        }
        // 变量不存在时，尝试作为块引用处理
        if (!this.inverted && v.isNone()) {
            if (let Some(blockContent) <- t.findBlock(this.name)) {
                for (elem in blockContent) {
                    elem.render(t, w, c)
                }
                w.tag()
                return
            }
        }
        w.tag()
        // 变量不存在且没有块时静默忽略
    }
    public func toString(): String {
        return "[section: ${name} inv: ${inverted} elems: ${elems}]"
    }
}

class CommentNode <: Node & ToString {
    CommentNode(let text: String) {
    }
    public func render(_: Template, w: Writer, _: Array<DataModel>): Unit {
        w.tag()
    }
    public func toString(): String {
        return "[comment: ${text}]"
    }
}

class PartialNode <: Node & ToString {
    PartialNode(let name: String) {
    }
    public func render(t: Template, w: Writer, c: Array<DataModel>): Unit {
        w.tag()
        if (let Some(template) <- t.partials.get(this.name)) {
            // 保存 Partial 模板的原始块状态（防止块泄漏到主模板）
            let savedBlocks = HashMap<String, ArrayList<Node>>()
            for ((name, content) in template.blocks) {
                savedBlocks[name] = content
            }
            let savedPendingOverrides = HashMap<String, ArrayList<Node>>()
            for ((name, content) in template.pendingOverrides) {
                savedPendingOverrides[name] = content
            }

            template.partials = t.partials
            template.render(w, c)

            // 恢复 Partial 模板的原始块状态
            template.blocks.clear()
            for ((name, content) in savedBlocks) {
                template.blocks[name] = content
            }
            template.pendingOverrides.clear()
            for ((name, content) in savedPendingOverrides) {
                template.pendingOverrides[name] = content
            }
        }
    }
    public func toString(): String {
        return "[partial: ${name}]"
    }
}

class DelimNode <: Node & ToString {
    DelimNode() {}
    public func render(_: Template, w: Writer, _: Array<DataModel>): Unit {
        w.tag()
    }
    public func toString(): String {
        return "[delim]"
    }
}

// BlockNode 表示块定义或引用
// isDefinition = true: 块定义 {{$name}}...{{/name}}
// isDefinition = false: 块引用 {{#name}}...{{/name}}
class BlockNode <: Node & ToString {
    BlockNode(let blockName: String, let content: ArrayList<Node>, let isDefinition: Bool) {}
    public func render(t: Template, w: Writer, c: Array<DataModel>): Unit {
        w.tag()
        if (this.isDefinition) {
            // 定义模式：注册块到模板，但不渲染内容
            // 注意：内容会在块引用时作为默认值渲染，或者在无引用时由模板的二次渲染处理
            t.registerBlock(this.blockName, this.content)
        } else {
            // 引用模式：先检查数据中是否有该字段
            let v = lookup(this.blockName, c)
            if (let Some(dm) <- v) {
                // 数据中有该字段，作为 section 处理
                let truthv = truth(v)
                if (truthv) {
                    w.text()
                    match (dm) {
                        case vv: DataModelSeq =>
                            if (vv.getItems().size > 0) {
                                for (item in vv.getItems()) {
                                    var l = ArrayList<DataModel>()
                                    l.add(item)
                                    l.add(all: c)
                                    let ctx = l.toArray()
                                    if (this.content.size > 0) {
                                        for (elem in this.content) {
                                            elem.render(t, w, ctx)
                                        }
                                    } else {
                                        // 空内容，渲染当前值
                                        let text = dmToString(item)
                                        if (t.escape) {
                                            w.write(escapeFn(text).toArray())
                                        } else {
                                            w.write(text.toArray())
                                        }
                                    }
                                }
                            }
                        case _ =>
                            if (this.content.size > 0) {
                                var l = ArrayList<DataModel>()
                                l.add(dm)
                                l.add(all: c)
                                let ctx = l.toArray()
                                for (elem in this.content) {
                                    elem.render(t, w, ctx)
                                }
                            } else {
                                // 空内容，渲染当前值
                                let text = dmToString(dm)
                                if (t.escape) {
                                    w.write(escapeFn(text).toArray())
                                } else {
                                    w.write(text.toArray())
                                }
                            }
                    }
                }
                return
            }
            // 数据中没有该字段，查找并渲染已定义的块
            // 优先从 parentTemplate（子模板）查找覆盖
            var blockContent: ?ArrayList<Node> = None
            if (let Some(parent) <- t.parentTemplate) {
                blockContent = parent.findBlock(this.blockName)
            }
            // 如果没有覆盖，使用当前模板的块内容（默认值）
            if (blockContent.isNone()) {
                blockContent = t.blocks.get(this.blockName)
            }
            if (let Some(content) <- blockContent) {
                for (elem in content) {
                    elem.render(t, w, c)
                }
            }
        }
    }
    public func toString(): String {
        let typeStr = if (this.isDefinition) {
            "def"
        } else {
            "ref"
        }
        return "[block:${typeStr} ${this.blockName}]"
    }
}

// ParentNode 表示模板继承
class ParentNode <: Node & ToString {
    ParentNode(let parentName: String, let overrideBlocks: HashMap<String, ArrayList<Node>>) {}
    public func render(t: Template, w: Writer, c: Array<DataModel>): Unit {
        w.tag()
        // 加载父模板
        if (let Some(parent) <- t.partials.get(this.parentName)) {
            // 设置父模板引用，这样 findBlock 可以递归查找
            parent.parentTemplate = Some(t)
            // 同时也设置子模板的父模板引用，形成双向链接
            t.parentTemplate = Some(parent)
            // 先将子模板的块覆盖注册到父模板的 pendingOverrides
            // 这样父模板在第一遍注册块定义时，不会覆盖子模板的覆盖
            for ((name, content) in this.overrideBlocks) {
                parent.registerBlockOverride(name, content)
            }
            // 渲染父模板（第一遍会跳过被覆盖的块，第二遍会应用覆盖）
            parent.partials = t.partials
            parent.render(w, c)
        } else if (!t.silentMiss) {
            throw MustacheException("parent template '${this.parentName}' not found")
        }
        // 如果 silentMiss=true，静默忽略
    }
    public func toString(): String {
        return "[parent: ${this.parentName}]"
    }
}

public type OptionFn = (Template) -> Unit

public type MustacheLambda = (String, (String) -> String) -> String

public let delimiters: (String, String) -> OptionFn = {
    start: String, end: String => return {
        t =>
            t.startDelim = start
            t.endDelim = end
    }
}
public let partial: (Template) -> OptionFn = {
    p: Template => return {
        t => t.partials[p.name] = p
    }
}
public let enableErrors: () -> OptionFn = {
    => return {
        t => t.silentMiss = false
    }
}
public let silentMiss: () -> OptionFn = {
    => return {
        t => t.silentMiss = true
    }
}
public let disableEscape: () -> OptionFn = {
    => return {
        t => t.escape = false
    }
}
public let withLambda: (String, MustacheLambda) -> OptionFn = {
    name: String, lam => return {
        t => t.lambdas[name] = lam
    }
}

public class Template {
    protected let name: String
    let elems = ArrayList<Node>()
    protected var partials = HashMap<String, Template>()
    var blocks = HashMap<String, ArrayList<Node>>() // 块存储
    var parentTemplate: ?Template = None // 父模板引用
    protected var startDelim = "{{"
    protected var endDelim = "}}"
    protected var silentMiss = true
    var escape = true
    var pendingOverrides = HashMap<String, ArrayList<Node>>() // 待处理的块覆盖（来自子模板）
    var lambdas = HashMap<String, MustacheLambda>() // 注册的 lambda 函数
    public init() {
        this.name = ""
    }
    public init(name: String, options: Array<OptionFn>) {
        super()
        this.name = name
        for (opt in options) {
            opt(this)
        }
    }

    public func parse(input: InputStream): Unit {
        let sr = StringReader(input)
        let content = sr.readToEnd()
        this.parse(content)
    }

    public func parse(content: String): Unit {
        let lex = Lexer(content, this.startDelim, this.endDelim)
        let parser = Parser(lex)
        let elems = parser.parse()
        this.elems.clear()
        this.elems.add(all: elems)
    }

    public func parse(bs: Array<Byte>): Unit {
        this.parse(String.fromUtf8(bs))
    }

    // 注册块到模板（如果存在 pending override，则不覆盖）
    func registerBlock(name: String, nodes: ArrayList<Node>): Unit {
        // 如果存在待处理的覆盖，则不覆盖（保持子模板的覆盖）
        if (!this.pendingOverrides.contains(name)) {
            this.blocks[name] = nodes
        }
    }

    // 注册块覆盖（来自子模板，优先级高于当前模板的块定义）
    func registerBlockOverride(name: String, nodes: ArrayList<Node>): Unit {
        this.pendingOverrides[name] = nodes
    }

    // 查找块（支持递归查找父模板）
    func findBlock(name: String): ?ArrayList<Node> {
        if (let Some(block) <- this.blocks.get(name)) {
            return Some(block)
        }
        // 递归查找父模板
        if (let Some(parent) <- this.parentTemplate) {
            return parent.findBlock(name)
        }
        return None
    }

    // 设置父模板
    func setParent(name: String): Unit {
        if (let Some(p) <- this.partials.get(name)) {
            this.parentTemplate = Some(p)
        }
    }

    func render(w: Writer, context: Array<DataModel>): Unit {
        // 第一遍：注册所有块定义（但不渲染内容）
        // 注意：如果有 pending override，则不覆盖（registerBlock 会检查）
        for (elem in this.elems) {
            match (elem) {
                case block: BlockNode =>
                    if (block.isDefinition) {
                        this.registerBlock(block.blockName, block.content)
                    }
                case _ => ()
            }
        }
        // 将 pending overrides 应用到 blocks（在第一遍之后）
        for ((name, content) in this.pendingOverrides) {
            this.blocks[name] = content
        }
        // 第二遍：渲染所有内容
        for (elem in this.elems) {
            try {
                elem.render(this, w, context)
            } catch (e: Exception) {
                if (!this.silentMiss) {
                    throw e
                }
            }
        }
        w.flush()
    }

    public func render<T>(w: OutputStream, context: Array<T>): Unit where T <: MustacheComponent {
        this.render(Writer(w), toDataModel(context))
    }

    public func render<T>(context: Array<T>): String where T <: MustacheComponent {
        var buf = ByteBuffer()
        let w = Writer(buf)
        this.render(w, toDataModel(context))
        return String.fromUtf8(buf.bytes())
    }
    public func renderBytes<T>(context: Array<T>): Array<Byte> where T <: MustacheComponent {
        var buf = ByteBuffer()
        let w = Writer(buf)
        this.render(w, toDataModel(context))
        return buf.bytes()
    }
}

func dmToString(data: DataModel): String {
    match (data) {
        case v: DataModelString => v.getValue()
        case v: DataModelInt => "${v.getValue()}"
        case v: DataModelFloat => "${v.getValue()}"
        case v: DataModelNull => ""
        case v: ToString => v.toString()
        case _ => data.toJson().toJsonString()
    }
}

func truth(data: ?DataModel): Bool {
    match (data) {
        case None => false
        case Some(v: DataModelNull) => false
        case Some(v: DataModelInt) => v.getValue() != 0
        case Some(v: DataModelFloat) => v.getValue() != 0.0
        case Some(v: DataModelString) => v.getValue() != ""
        case Some(v: DataModelBool) => v.getValue()
        case Some(v: DataModelSeq) => v.getItems().size > 0
        case _ => true
    }
}

func escapeFn(s: String): String {
    if (s.indexOf(#"'"&<>"#).isSome()) {
        return s
    }
    var b = StringBuilder()
    for (r in s.toRuneArray()) {
        match (r) {
            case r'"' => b.append("&quot;")
            case r'\'' => b.append("&apos;")
            case r'&' => b.append("&amp;")
            case r'<' => b.append("&lt;")
            case r'>' => b.append("&gt;")
            case _ => b.append(r)
        }
    }
    return b.toString()
}

func toDataModel<T>(context: Array<T>): Array<DataModel> where T <: MustacheComponent {
    let list = ArrayList<DataModel>(context.size)
    for (ctx in context) {
        list.add(ctx.mustache())
    }
    return list.toArray()
}
