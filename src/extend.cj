package mustache

import std.collection.{ArrayList, HashMap, HashSet}
import stdx.serialization.serialization.*

// 明确重导出 DataModel 相关类型，不重导出 field 函数（避免与下面的 MustacheComponent 版本冲突）
public import stdx.serialization.serialization.{
    DataModel,
    DataModelStruct,
    DataModelSeq,
    DataModelInt,
    DataModelFloat,
    DataModelString,
    DataModelBool,
    DataModelNull,
    Field,
    Serializable,
    DataModelException
}

extend Int8 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelInt(Int64(this))
    }
}
extend Int16 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelInt(Int64(this))
    }
}
extend Int32 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelInt(Int64(this))
    }
}
extend Int64 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelInt(this)
    }
}

extend UInt8 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelInt(Int64(this))
    }
}
extend UInt16 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelInt(Int64(this))
    }
}
extend UInt32 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelInt(Int64(this))
    }
}
extend UInt64 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelInt(Int64(this))
    }
}

extend Float16 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelFloat(Float64(this))
    }
}
extend Float32 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelFloat(Float64(this))
    }
}
extend Float64 <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelFloat(this)
    }
}

extend Rune <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelString(String(this))
    }
}
extend String <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelString(this)
    }
}

extend Bool <: MustacheComponent{
    public func mustache(): DataModel {
        return DataModelBool(this)
    }
}

extend<T> Array<T> <: MustacheComponent where T <: MustacheComponent  {
     public func mustache(): DataModel {
        let data = DataModelSeq()
        for (item in this) {
            data.add(item.mustache())
        }
        return data
    }
}
extend<T> ArrayList<T> <: MustacheComponent where T <: MustacheComponent{
    public func mustache(): DataModel {
        let data = DataModelSeq()
        for (item in this) {
            data.add(item.mustache())
        }
        return data
    }
}
extend<T> HashSet<T> <: MustacheComponent where T <: MustacheComponent {
    public func mustache(): DataModel {
        let data = DataModelSeq()
        for (item in this) {
            data.add(item.mustache())
        }
        return data
    }
}
extend<K, V> HashMap<K, V> <: MustacheComponent where K <: ToString & MustacheComponent, V <: MustacheComponent {
    public func mustache(): DataModel {
        let data = DataModelStruct()
        for ((key, value) in this) {
            data.add(Field(key.toString(), value.mustache()))
        }
        return data
    }
}

extend<T> Option<T> <: MustacheComponent where T <: MustacheComponent{
    public func mustache(): DataModel {
        if (let None <- this) {
            return DataModelNull()
        }
        return this.getOrThrow().mustache()
    }
}

// 为 MustacheComponent 提供便捷的 field 函数
// 避开 Serializable<T> 的类型推断问题，提供更好的用户体验
public func field<T>(name: String, value: T): Field
    where T <: MustacheComponent {
    return Field(name, value.mustache())
}

// 为 ArrayList 特化，提供更精确的类型推断
public func field<T>(name: String, value: ArrayList<T>): Field
    where T <: MustacheComponent {
    return Field(name, value.mustache())
}

// 为 Array 特化
public func field<T>(name: String, value: Array<T>): Field
    where T <: MustacheComponent {
    return Field(name, value.mustache())
}

// 为 HashSet 特化
public func field<T>(name: String, value: HashSet<T>): Field
    where T <: MustacheComponent & Hashable & Equatable<T> {
    return Field(name, value.mustache())
}