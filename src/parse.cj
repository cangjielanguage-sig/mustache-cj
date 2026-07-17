package mustache

import std.collection.ArrayList
import std.collection.HashMap

public class ParserException <: Exception {
    init(t: Token, message: String) {
        super("${t.line}:${t.col} syntax error: ${message}")
    }
    init(message: String) {
        super(message)
    }
}

class Parser {
    var lexer: ?Lexer = None
    var buf = ArrayList<Token>()
    let ast = ArrayList<Node>()
    init(lex: Lexer) {
        this.lexer = lex
    }
    init(b: ArrayList<Token>) {
        this.buf.add(all:b)
        this.buf.add(Token(TokenType.EOF, "", 0, 0))
    }
    func read(): Token {
        if (this.buf.size > 0) {
            let r = this.buf[0]
            this.buf = this.buf[1..]
            return r
        }
        let t = this.lexer?.token()
        return t.getOrThrow()
    }

    func readn(n: Int64): ArrayList<Token> {
        let tokens = ArrayList<Token>(n)
        while (true) {
            let token = this.read()
            tokens.add(token)
            if (token.typ == TokenType.EOF) {
                break
            }
            if (tokens.size == n) {
                break
            }
        }
        return tokens
    }

    func readt(t: TokenType): ArrayList<Token> {
        let tokens = ArrayList<Token>()
        while (true) {
            let token = this.read()
            tokens.add(token)
            if (token.typ == TokenType.EOF) {
                throw ParserException("token ${t} not found")
            }
            if (token.typ == t) {
                break
            }
        }
        return tokens
    }

    func readv(t: Token): ArrayList<Token> {
        let tokens = ArrayList<Token>()
        while (true) {
            let read = this.readt(t.typ)
            tokens.add(all:read)
            if (read.size > 0 && read[read.size - 1].val == t.val) {
                break
            }
        }
        return tokens
    }

    func peek(): Token {
        if (this.buf.size > 0) {
            return this.buf[0]
        }
        let t = this.lexer?.token()
        let tt = t.getOrThrow()
        this.buf.add(tt)
        return tt
    }

    func peekn(n: Int64): ArrayList<Token> {
        if (this.buf.size > n) {
            return this.buf[..n]
        }
        var i = this.buf.size
        while (i < n) {
            let t = this.lexer?.token()
            let tt = t.getOrThrow()
            this.buf.add(tt)
            if (tt.typ == TokenType.EOF) {
                return this.buf
            }
        }
        return this.buf
    }

    func parse(): ArrayList<Node> {
        var nodes = ArrayList<Node>()
        while (true) {
            let token = this.read()
            match (token.typ) {
                case TokenType.EOF => break
                case TokenType.Error => throw ParserException(token, token.val)
                case TokenType.Text => nodes.add(TextNode(token.val))
                case TokenType.LeftDelim =>
                    let node = this.parseTag()
                    nodes.add(node)
                case TokenType.RawStart =>
                    let node = this.parseRawTag()
                    nodes.add(node)
                case TokenType.SetDelim => nodes.add(DelimNode())
                case _ => ()
            }
        }
        return nodes
    }
    func parseTag(): Node {
        let token = this.read()
        match (token.typ) {
            case TokenType.Identifier => return this.parseVar(token, true)
            case TokenType.RawStart => return this.parseRawTag()
            case TokenType.RawAlt => return this.parseVar(this.read(), false)
            case TokenType.Comment => return this.parseComment()
            case TokenType.SectionInverse => return this.parseSection(true)
            case TokenType.SectionStart => return this.parseSection(false)
            case TokenType.Partial => return this.parsePartial()
            case TokenType.BlockDef => return this.parseBlockDef()
            case TokenType.ParentTag => return this.parseParent()
            case _ => throw ParserException(token, "unreachable code ${token}")
        }
    }
    func parseRawTag(): Node {
        let t = this.read()
        let e = ParserException(t, "unexpected token ${t}")
        if (t.typ != TokenType.Identifier) {
            throw e
        }
        var next = this.read()
        if (next.typ != TokenType.RawEnd) {
            throw e
        }
        next = this.read()
        if (next.typ != TokenType.RightDelim) {
            throw e
        }
        return VarNode(t.val, false)
    }
    func parseVar(ident: Token, escape: Bool): Node {
        let t = this.read()
        if (t.typ != TokenType.RightDelim) {
            throw ParserException(t, "unexpected token ${t}")
        }
        return VarNode(ident.val, escape)
    }
    func parseComment(): Node {
        var comment: String = ""
        var node: Node = TextNode("text: String")
        while (true) {
            let t = this.read()
            match (t.typ) {
                case TokenType.EOF => throw ParserException(t, "unexpected token ${t}")
                case TokenType.Error => throw ParserException(t, t.val)
                case TokenType.RightDelim => return CommentNode(comment)
                case _ => comment += t.val
            }
        }
        return node
    }
    func parseSection(inverse: Bool): Node {
        let t = this.read()
        if (t.typ != TokenType.Identifier) {
            throw ParserException(t, "unexpected token ${t}")
        }
        let next = this.read()
        if (next.typ != TokenType.RightDelim) {
            throw ParserException(t, "unexpected token ${t}")
        }
        var tokens = ArrayList<Token>()
        var stack = 1
        while (true) {
            let read = this.readv(t)
            tokens.add(all:read)
            if (read.size > 1) {
                let tt = read[read.size - 2]
                match (tt.typ) {
                    case TokenType.SectionStart | TokenType.SectionInverse => stack++
                    case TokenType.SectionEnd => stack--
                    case _ => ()
                }
            }
            if (stack == 0) {
                break
            }
        }

        // 重建原始模板文本（lambda 需要用）
        let contentTokens = tokens[..tokens.size - 3]
        let rawContent = reconstructRawContent(contentTokens)

        let nodes = Parser(tokens[..tokens.size - 3]).parse()

        // 如果内容为空（或只有空白文本），且不是 inverted section
        // 则将其视为块引用
        if (!inverse && nodes.size == 0) {
            return BlockNode(t.val, nodes, false)
        }
        // 检查是否只有空白文本节点
        if (!inverse && nodes.size == 1) {
            match (nodes[0]) {
                case tn: TextNode =>
                    if (tn.text.isAsciiBlank()) {
                        return BlockNode(t.val, ArrayList<Node>(), false)
                    }
                case _ => ()
            }
        }

        return SectionNode(t.val, inverse, nodes, rawContent)
    }
    func parsePartial(): Node {
        let t = this.read()
        if (t.typ != TokenType.Identifier) {
            throw ParserException(t, "unexpected token ${t}")
        }
        let next = this.read()
        if (next.typ != TokenType.RightDelim) {
            throw ParserException(t, "unexpected token ${t}")
        }
        return PartialNode(t.val)
    }

    // parseBlockDef 解析块定义 {{$name}}...{{/name}}
    func parseBlockDef(): Node {
        let t = this.read()
        if (t.typ != TokenType.Identifier) {
            throw ParserException(t, "expected identifier after $, got ${t}")
        }
        let blockName = t.val
        let next = this.read()
        if (next.typ != TokenType.RightDelim) {
            throw ParserException(next, "expected }} after block name, got ${next}")
        }

        // 收集块内容，直到遇到 {{/name}}
        var tokens = ArrayList<Token>()
        var stack = 1
        while (stack > 0) {
            let token = this.read()
            tokens.add(token)
            if (token.typ == TokenType.EOF) {
                throw ParserException("unclosed block definition ${blockName}")
            }
            if (token.typ == TokenType.BlockDef) {
                stack++
            } else if (token.typ == TokenType.SectionEnd) {
                // 需要检查后面的 Identifier 是否匹配块名
                let nextToken = this.peek()
                if (nextToken.typ == TokenType.Identifier && nextToken.val == blockName) {
                    // 找到匹配的结束标记
                    stack--
                    // 读取后续 token 直到 RightDelim
                    let t1 = this.read()  // Identifier
                    tokens.add(t1)
                    let t2 = this.read()  // RightDelim
                    tokens.add(t2)
                } else {
                    // 不匹配，但需要读取完整的 section 结束标记
                    if (nextToken.typ == TokenType.Identifier) {
                        let t1 = this.read()  // Identifier
                        tokens.add(t1)
                        let t2 = this.peek()
                        if (t2.typ == TokenType.RightDelim) {
                            let t3 = this.read()  // RightDelim
                            tokens.add(t3)
                        }
                    } else if (nextToken.typ == TokenType.RightDelim) {
                        let t1 = this.read()  // RightDelim
                        tokens.add(t1)
                    }
                }
            }
        }
        let nodes = Parser(tokens[..tokens.size - 4]).parse()
        return BlockNode(blockName, nodes, true)
    }

    // parseParent 解析父模板继承 {{<parent}}...{{/parent}}
    func parseParent(): Node {
        let t = this.read()
        if (t.typ != TokenType.Identifier) {
            throw ParserException(t, "expected identifier after <, got ${t}")
        }
        let parentName = t.val
        let next = this.read()
        if (next.typ != TokenType.RightDelim) {
            throw ParserException(next, "expected }} after parent name, got ${next}")
        }

        // 收集子模板中的块覆盖定义
        var tokens = ArrayList<Token>()
        var stack = 1
        while (stack > 0) {
            let token = this.read()
            tokens.add(token)
            if (token.typ == TokenType.EOF) {
                throw ParserException("unclosed parent template ${parentName}")
            }
            if (token.typ == TokenType.ParentTag) {
                stack++
            } else if (token.typ == TokenType.SectionEnd) {
                // 需要检查后面的 Identifier 是否匹配父模板名
                let nextToken = this.peek()
                if (nextToken.typ == TokenType.Identifier && nextToken.val == parentName) {
                    // 找到匹配的结束标记
                    stack--
                    // 读取后续 token 直到 RightDelim
                    let t1 = this.read()  // Identifier
                    tokens.add(t1)
                    let t2 = this.read()  // RightDelim
                    tokens.add(t2)
                } else {
                    // 不匹配，但需要读取完整的 section 结束标记
                    if (nextToken.typ == TokenType.Identifier) {
                        let t1 = this.read()  // Identifier
                        tokens.add(t1)
                        let t2 = this.peek()
                        if (t2.typ == TokenType.RightDelim) {
                            let t3 = this.read()  // RightDelim
                            tokens.add(t3)
                        }
                    } else if (nextToken.typ == TokenType.RightDelim) {
                        let t1 = this.read()  // RightDelim
                        tokens.add(t1)
                    }
                }
            }
        }

        // 解析块覆盖内容
        var overrideBlocks = HashMap<String, ArrayList<Node>>()
        let contentNodes = Parser(tokens[..tokens.size - 4]).parse()

        // 从 contentNodes 中提取 BlockDef 节点
        var i = 0
        while (i < contentNodes.size) {
            let node = contentNodes[i]
            match (node) {
                case blockNode: BlockNode =>
                    if (blockNode.isDefinition) {
                        overrideBlocks[blockNode.blockName] = blockNode.content
                    }
                case _ => ()
            }
            i++
        }

        return ParentNode(parentName, overrideBlocks)
    }
}

// 从 tokens 重建原始模板文本
// 直接拼接 token 的 val 即可还原原始文本（包含分隔符）
func reconstructRawContent(tokens: ArrayList<Token>): String {
    var sb = StringBuilder()
    for (token in tokens) {
        sb.append(token.val)
    }
    return sb.toString()
}
