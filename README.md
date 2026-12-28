# Sera

Describe a Blood type once, then read and write it in any format.

```blood
@derive(sera.Model)
pub struct Block {
    pub id: u64
    @sera.Model(rename: "data", bytes) pub bytes: Vec<u8>
    pub note: Option<str>
}

let packed = sera_msgpack.encode(block)?
let same = sera_msgpack.decode<Block>(packed)?
let cbor = sera_cbor.encode(block)
let json = sera_json.encode(block)?
```

**Status:** 0.1, for Blood 0.0.25. Early, like Blood itself. Expect breaking changes.

## Packages

| Folder | Package | What it does |
|---|---|---|
| `core` | `sera` | The `sera.Model` trait and its derive |
| `msgpack` | `sera_msgpack` | MessagePack, on Blood's own `msgpack` |
| `cbor` | `sera_cbor` | CBOR, on Blood's own `cbor` |
| `json` | `sera_json` | JSON, on Blood's own parser. Not in v0.1.0 |

Add the ones you need to `deps` in your `package.blood`:

```blood
Dep { name: "sera", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.1.0", path: "core" } }
Dep { name: "sera_msgpack", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.1.0", path: "msgpack" } }
```

## What the derive covers

- **Types:** structs and enums made of integers, floats, `bool`, `str`, `Vec`, `Option`, `Box`, `Map<str, T>` and other types that derive `sera.Model`, including types that contain themselves and, after v0.1.0, generic ones such as `Page<T>`.
- **Options:** `rename` on fields and variants. `bytes` on a `Vec<u8>` field makes it binary data instead of a list of numbers.
- **Reading:** fields can come in any order, and unknown ones are skipped. A missing `Option` is `.None`, and a missing field with a literal default gets that default. A repeated field fails.
- **Enums:** a variant without fields is its name. One with fields is a one-entry map from its name.

## Errors

A failure says where it is and what was there:

    shapes[1].Circle.center.y: expected a signed integer in range, found null

```blood
let order = try { sera_json.decode<Order>(text)? } catch {
    std.json.Bad { at, .. } => fail Oops { why: "broken JSON at byte $at" },
    e => fail Oops { why: e.message() },
}
```

## Limits

- JSON has no binary type, so `bytes` fields are lists of numbers there, as in `std.Json`.
- No refined types, MessagePack timestamps or CBOR tags.
- Values pass through an in-memory list of tokens, so this will be slower than code written for one format. `blood bench bench` compares the two; it needs Clang. [DESIGN.md](DESIGN.md) explains why it works this way.

## JSON

`sera_json` writes the same JSON as `@derive(std.Json)` for the types in the tests, and each can read the other's. It ignores `@std.Json(..)` options, so use `@sera.Model(..)` for those. If JSON is all you need, `std.Json` is the simpler choice.

## Tests

    blood test --engine vm

This came out of [anomalyco/blood#2881](https://github.com/anomalyco/blood/issues/2881), and the tests include its example byte for byte. Sera isn't an official Blood project.

## License

[MIT](LICENSE)
