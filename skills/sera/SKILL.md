---
name: sera
description: Read and write Blood types as JSON, TOML, YAML, MessagePack or CBOR with Sera (github.com/m-srk/sera). Use in a Blood project when it needs a config file, one type in more than one format, MessagePack or CBOR for its own types, or options such as flatten, alias, tagged enums and rejecting unknown fields.
---

# Sera

Sera is for [Blood](https://github.com/anomalyco/blood) 0.0.30, the programming language by Anomaly. You put `@derive(sera.Model)` on a type, and each format package can then read and write it.

## When to use it

- **Use Sera** for a config file in TOML or YAML, for your own types as MessagePack or CBOR, or when one type needs several formats.
- **Use `@derive(std.Json)`** when JSON is all the project needs. It's in the standard library and faster.
- **Use Blood's `protobuf` package** for Protobuf. Sera doesn't do it.

## Install

Add `sera` and the formats you need to `deps` in `package.blood`, then run `blood pkg lock`. The folders are `core`, `json`, `toml`, `yaml`, `msgpack` and `cbor`.

```blood
Dep { name: "sera", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "core" } }
Dep { name: "sera_json", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "json" } }
Dep { name: "sera_toml", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "toml" } }
```

Code that names a format's own error, such as `toml.Error` below, also needs that package in `deps`:

```blood
Dep { name: "toml", source: .Blood }
```

## Functions

| Package | Write | Read | Reading fails with |
|---|---|---|---|
| `sera_json` | `encode(x)?` gives `str` | `decode<T>(text)?` | `std.json.Bad`, `sera.Bad` |
| `sera_toml` | `encode(x)?` gives `str` | `decode<T>(text)?` | `toml.Error`, `sera.Bad` |
| `sera_yaml` | `encode(x)?` gives `str` | `decode<T>(text)?` | `yaml.Error`, `sera.Bad` |
| `sera_msgpack` | `encode(x)?` gives `Vec<u8>` | `decode<T>(bytes)?` | `msgpack.Error`, `sera.Bad` |
| `sera_cbor` | `encode(x)` gives `Vec<u8>` and can't fail | `decode<T>(bytes)?` | `cbor.Error`, `sera.Bad` |

`sera.Bad.message()` is one line that says where the problem is, such as `limits.per_minute: expected an unsigned integer in range, found text`. A newer Sera than 0.4.0 starts TOML errors with `line 7 col 13: `, and has them as `line` and `col`, so match on the end of a message and not on all of it.

## Example

```blood
namespace app

@derive(sera.Model)
pub struct Limits { pub per_minute: u32 = 60, pub burst: Option<u32> }

@derive(sera.Model)
@sera.Model(tag: "type", rename_all: "snake_case")
pub enum Store { Memory, OnDisk { path: str } }

@derive(sera.Model)
@sera.Model(deny_unknown_fields)
pub struct Config {
    @sera.Model(alias: "hostname") pub host: str
    pub limits: Limits
    pub store: Store
    @sera.Model(omit_empty) pub tags: Vec<str>
}

priv fn load(text: str) -> str {
    try { sera_json.encode(sera_toml.decode<Config>(text)?)? } catch {
        toml.Error { line, msg, .. } => "line $line: $msg",
        e => e.message(),
    }
}

test "a config file" {
    let good = "hostname = \"a.example\"\n[limits]\nburst = 5\n[store]\ntype = \"on_disk\"\npath = \"/tmp\""
    assert load(good) == "{\"host\":\"a.example\",\"limits\":{\"per_minute\":60,\"burst\":5},\"store\":{\"type\":\"on_disk\",\"path\":\"/tmp\"}}"
    assert load("host = \"a\"\nprot = 1\nlimits = {}\nstore = { type = \"memory\" }").ends_with("expected a known field, found `prot`")
}
```

## Options

They go in `@sera.Model(..)`, below `@derive(sera.Model)` for a type, or in front of a field or variant.

- **Struct:** `rename_all: "camelCase"`, `deny_unknown_fields`
- **Enum:** `tag: "type"`, `rename_all`, `rename_all_fields`, `deny_unknown_fields`
- **Variant:** `rename: "x"`, `alias: "x"`
- **Field:** `rename: "x"`, `alias: "x"`, `omit_empty`, `skip`, `flatten`, `bytes` (binary data in a `Vec<u8>`), `put: f` and `take: g` (your own functions, for a type from another package)

A field's default is Blood's own: `pub port: u16 = 8080`.

These are on `main`, and not in 0.4.0:

- **Enum:** `untagged` writes a variant as its value alone, so `enum Source { Path(str), Full { path: str } }` reads `"x"` and `{"path":"x"}`. Each variant has to be a different kind of value: a bool, an integer, a float, text, a sequence or a map.
- **Field:** `min: 1`, `max: 64` for a number, `min_len` and `max_len` for a `str`, `min_items` and `max_items` for a `Vec`. They also go on an `Option` of one, and take whole numbers.
- A field can have a refined number type, such as `type Percent = u8 where self <= 100`, but not inside an `Option` or a `Vec`.

## Watch out for

- Put `deny_unknown_fields` on config types. Without it, a misspelled optional field is ignored.
- A `Vec<u8>` without `bytes` is a list of numbers.
- `flatten` works on a struct, an enum with `tag`, or one `Map<str, _>`.
- TOML has no null. A `.None` field is left out, but `.None` inside a list fails.
- There are no date types. They're text in TOML, and MessagePack timestamps and CBOR tags are refused.
- Without `tag`, a variant with fields is a map with one entry: `{"OnDisk":{"path":".."}}`.

The [README](https://github.com/m-srk/sera#readme) has every option in detail.
