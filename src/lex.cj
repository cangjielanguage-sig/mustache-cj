package mustache

import std.io.{StringWriter, ByteBuffer}
import std.collection.ArrayDeque
import std.deriving.*

interface State {
    func state(lex: Lexer): ?State
}

type StateFn = (State) -> State

@Derive[Equatable, ToString]
enum TokenType {
    Error
    | EOF
    | Identifier // alphanumeric identifier
    | LeftDelim // {{ left action delimiter
    | RightDelim // }} right action delimiter
    | Text // plain text
    | Comment // {{! this is a comment and is ignored}}
    | SectionStart // {{#foo}} denotes a section start
    | SectionInverse // {{^foo}} denotes an inverse section start
    | SectionEnd // {{/foo}} denotes the closing of a section
    | RawStart // { denotes the beginning of an unencoded identifier
    | RawEnd // } denotes the end of an unencoded identifier
    | RawAlt // {{&foo}} is an alternative way to define raw tags
    | Partial // {{>foo}} denotes a partial
    | SetDelim // {{={% %}=}} sets delimiters to {% and %}
    | SetLeftDelim // denotes a custom left delimiter
    | SetRightDelim // denotes a custom right delimiter
    | BlockDef // {{$foo}} denotes a block definition start
    | BlockEnd // {{/foo}} denotes the closing of a block (reused for sections and blocks)
    | ParentTag // {{<parent}} denotes a parent template inheritance
}

class Token <: ToString {
    Token(let typ: TokenType, let val: String, let line: Int64, let col: Int64) {}
    public func toString(): String {
        return "${typ}:${val}"
    }
}

class Lexer <: ToString {
    let runeArray: Array<Rune>
    var leftDelimRunes: Array<Rune>
    var rightDelimRunes: Array<Rune>
    var state: ?State = None
    var pos: Int64 = 0
    var start: Int64 = 0
    let tokens = ArrayDeque<Token>()
    init(input: String, leftDelim: String, rightDelim: String) {
        super()
        this.runeArray = input.toRuneArray()
        this.leftDelimRunes = leftDelim.toRuneArray()
        this.rightDelimRunes = rightDelim.toRuneArray()
        this.state = StateText()
    }
    func next(): ?Rune {
        if (this.pos >= this.runeArray.size) {
            return None
        }
        let r = this.runeArray[this.pos]
        this.pos += 1
        return Some(r)
    }
    func seek(n: Int64) {
        this.pos += n
    }
    func peek(): ?Rune {
        if (this.pos >= this.runeArray.size) {
            return None
        }
        return Some(this.runeArray[this.pos])
    }
    func backup(): Unit {
        this.pos -= 1
    }
    func emit(t: TokenType): Unit {
        let runeSlice = this.runeArray[this.start..this.pos]
        this.tokens.addLast(Token(t, String(runeSlice), this.lineNum(), this.columnNum()))
        this.start = this.pos
    }
    func ignore(): Unit {
        this.start = this.pos
    }
    func lineNum(): Int64 {
        var count = 1
        let end = if (this.pos > this.runeArray.size) { this.runeArray.size } else { this.pos }
        for (i in 0..end) {
            if (this.runeArray[i] == r'\n') {
                count += 1
            }
        }
        return count
    }
    func columnNum(): Int64 {
        var col = 0
        let end = if (this.pos > this.runeArray.size) { this.runeArray.size } else { this.pos }
        for (i in 0..end) {
            if (this.runeArray[i] == r'\n') {
                col = 0
            } else {
                col += 1
            }
        }
        return col
    }
    func errorf(format: String): ?State {
        this.tokens.addLast(Token(TokenType.Error, format, this.lineNum(), this.columnNum()))
        return None
    }
    func token(): Token {
        var t: ?Token = None
        while (true) {
            if (let Some(v) <- this.tokens.removeFirst()) {
                t = v
                break
            }
            this.state = this.state?.state(this) ?? None
        }
        return t.getOrThrow()
    }
    func setLeftDelim(s: String): Unit {
        this.leftDelimRunes = s.toRuneArray()
    }
    func setRightDelim(s: String): Unit {
        this.rightDelimRunes = s.toRuneArray()
    }
    public func toString(): String {
        let sb = StringBuilder()
        sb.append("Index: ")
        sb.append(this.pos)
        sb.append("\nCurrent: ")
        if (this.pos < this.runeArray.size) {
            sb.append(this.runeArray[this.pos])
        } else {
            sb.append("EOF")
        }
        sb.append("\nBuffer: ")
        let runeSlice = this.runeArray[this.start..this.pos]
        sb.append(String(runeSlice))
        sb.append("\n")
        return sb.toString()
    }
}

struct StateText <: State {
    init() {}
    public func state(lex: Lexer): ?State {
        while (true) {
            if (runeArrayStartsWith(lex.runeArray, lex.pos, lex.leftDelimRunes)) {
                if (lex.pos > lex.start) {
                    lex.emit(TokenType.Text)
                }
                return StateLeftDelim()
            }
            if (let None <- lex.next()) {
                break
            }
        }
        if (lex.pos > lex.start) {
            lex.emit(TokenType.Text)
        }
        lex.emit(TokenType.EOF)
        return None
    }
}

struct StateLeftDelim <: State {
    init() {}
    public func state(lex: Lexer): ?State {
        lex.seek(lex.leftDelimRunes.size)
        if (lex.peek() == Some(r'=')) {
            lex.next()
            return StateSetDelim()
        }
        lex.emit(TokenType.LeftDelim)
        return StateTag()
    }
}

struct StateRightDelim <: State {
    init() {}
    public func state(lex: Lexer): ?State {
        // 直接添加带分隔符值的 token
        lex.tokens.addLast(Token(TokenType.RightDelim, String(lex.rightDelimRunes), lex.lineNum(), lex.columnNum()))
        lex.pos += lex.rightDelimRunes.size  // 推进 pos
        lex.start = lex.pos  // 对齐 start
        return StateText()
    }
}

struct StateSetDelim <: State {
    init() {}
    public func state(lex: Lexer): ?State {
        // 构造结束标记的 rune 数组: = + rightDelim
        let endRunes = [r'='].concat(lex.rightDelimRunes)

        let i = lex.runeArray.indexOf(endRunes, lex.pos)
        if (i.isNone()) {
            return lex.errorf("unclosed tag")
        }
        let targetPos = i.getOrThrow()

        // 从 runeArray 中提取分隔符内容
        let delimRunes = lex.runeArray[lex.pos..targetPos]
        // 找到空格的位置
        var spaceIndex = -1
        for (idx in 0..delimRunes.size) {
            if (delimRunes[idx] == r' ') {
                spaceIndex = idx
                break
            }
        }

        if (spaceIndex <= 0) {
            lex.errorf("set delimiters should be separated by a space")
        }

        // 提取左右分隔符
        let leftDelimArr = delimRunes[0..spaceIndex]
        let rightDelimArr = delimRunes[(spaceIndex + 1)..]

        lex.setLeftDelim(String(leftDelimArr))
        lex.setRightDelim(String(rightDelimArr))

        // 移动到 endRunes 之后
        lex.pos = targetPos + endRunes.size
        lex.start = lex.pos
        // 发出 SetDelim token（值应为空）
        lex.tokens.addLast(Token(TokenType.SetDelim, "", lex.lineNum(), lex.columnNum()))
        return StateText()
    }
}

struct StateTag <: State {
    init() {}
    public func state(lex: Lexer): ?State {
        // 检查 }} (RawEnd)
        if (lex.peek() == Some(r'}') && runeArrayStartsWith(lex.runeArray, lex.pos + 1, lex.rightDelimRunes)) {
            lex.seek(1)
            lex.emit(TokenType.RawEnd)
            return StateRightDelim()
        }
        // 检查 rightDelim
        if (runeArrayStartsWith(lex.runeArray, lex.pos, lex.rightDelimRunes)) {
            return StateRightDelim()
        }
        let r = lex.next()
        if (r.isNone()) {
            return lex.errorf("unclosed action")
        }
        let rr = r.getOrThrow()
        if (rr == r'\n') {
            return lex.errorf("unclosed action")
        } else if (rr.isAsciiWhiteSpace()) {
            lex.ignore()
        } else if (rr == r'!') {
            // 直接添加值为 "!" 的 Comment token
            lex.tokens.addLast(Token(TokenType.Comment, "!", lex.lineNum(), lex.columnNum()))
            return StateComment()
        } else if (rr == r'#') {
            lex.emit(TokenType.SectionStart)
        } else if (rr == r'^') {
            lex.emit(TokenType.SectionInverse)
        } else if (rr == r'/') {
            lex.emit(TokenType.SectionEnd)
        } else if (rr == r'&') {
            lex.emit(TokenType.RawAlt)
        } else if (rr == r'>') {
            lex.emit(TokenType.Partial)
        } else if (rr == r'<') {
            // {{<parent}} 父模板继承，直接添加值为 "<" 的 token
            lex.tokens.addLast(Token(TokenType.ParentTag, "<", lex.lineNum(), lex.columnNum()))
            lex.ignore()
        } else if (rr == r'$') {
            // {{$name}} 块定义，直接添加值为 "$" 的 token
            lex.tokens.addLast(Token(TokenType.BlockDef, "$", lex.lineNum(), lex.columnNum()))
            lex.ignore()
        } else if (rr == r'{') {
            lex.emit(TokenType.RawStart)
        } else if (alphanum(rr)) {
            lex.backup()
            return StateIdent()
        } else {
            return lex.errorf("unrecognized character in action: %#U")
        }

        return StateTag()
    }
}

struct StateComment <: State {
    init() {}
    public func state(lex: Lexer): ?State {
        let i = lex.runeArray.indexOf(lex.rightDelimRunes, lex.pos)
        if (i.isNone()) {
            return lex.errorf("unclosed tag")
        }
        let targetPos = i.getOrThrow()
        // 手动添加注释内容的 Text token
        let contentSlice = lex.runeArray[lex.pos..targetPos]
        lex.tokens.addLast(Token(TokenType.Text, String(contentSlice), lex.lineNum(), lex.columnNum()))
        // 发出 RightDelim token
        lex.tokens.addLast(Token(TokenType.RightDelim, String(lex.rightDelimRunes), lex.lineNum(), lex.columnNum()))
        // 移动到 rightDelim 之后
        lex.pos = targetPos + lex.rightDelimRunes.size
        lex.start = lex.pos
        return StateText()
    }
}

struct StateIdent <: State {
    init() {}
    public func state(lex: Lexer): ?State {
        while (true) {
            let r = lex.next()
            if (let Some(v) <- r) {
                if (alphanum(v)) {
                    continue
                }
            }
            lex.backup()
            lex.emit(TokenType.Identifier)
            break
        }
        return StateTag()
    }
}

func alphanum(r: Rune): Bool {
    return r == r'_' || r == r'.' || r.isAsciiNumber() || r.isAsciiLetter()
}

func runeArrayStartsWith(arr: Array<Rune>, pos: Int64, pattern: Array<Rune>): Bool {
    if (pos + pattern.size > arr.size) {
        return false
    }
    for (i in 0..pattern.size) {
        if (arr[pos + i] != pattern[i]) {
            return false
        }
    }
    return true
}
