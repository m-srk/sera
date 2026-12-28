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
```

**Status:** 0.1, for Blood 0.0.25. Early, like Blood itself. Expect breaking changes.

## Packages

| Folder | Package | What it does |
|---|---|---|
| `core` | `sera` | The `sera.Model` trait and its derive |
| `msgpack` | `sera_msgpack` | MessagePack, on Blood's own `msgpack` |
| `cbor` | `sera_cbor` | CBOR, on Blood's own `cbor` |

Add the ones you need to `deps` in your `package.blood`:

```blood
Dep { name: "sera", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.1.0", path: "core" } }
Dep { name: "sera_msgpack", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.1.0", path: "msgpack" } }
```

## What the derive covers

- **Types:** structs and enums made of integers, floats, `bool`, `str`, `Vec`, `Option`, `Box`, `Map<str, T>` and other types that derive `sera.Model`, including types that contain themselves.
- **Options:** `rename` on fields and variants. `bytes` on a `Vec<u8>` field makes it binary data instead of a list of numbers.
- **Reading:** fields can come in any order, and unknown ones are skipped. A missing `Option` is `.None`, and a missing field with a literal default gets that default. A repeated field fails.
- **Enums:** a variant without fields is its name. One with fields is a one-entry map from its name.

## Limits

- No JSON yet. Use `std.Json` for that.
- No generic types, refined types, MessagePack timestamps or CBOR tags.
- Values pass through an in-memory list of tokens, so this will be slower than code written for one format. It hasn't been benchmarked. [DESIGN.md](DESIGN.md) explains why it works this way.

## Tests

    blood test --engine vm

This came out of [anomalyco/blood#2881](https://github.com/anomalyco/blood/issues/2881), and the tests include its example byte for byte. Sera isn't an official Blood project.

## License

[MIT](LICENSE)
