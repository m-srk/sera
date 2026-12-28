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
let toml = sera_toml.encode(block)?
let yaml = sera_yaml.encode(block)?
```

**Status:** 0.3 in development, for Blood 0.0.25. Early, like Blood itself. Expect breaking changes. [DESIGN.md](DESIGN.md) explains how it works.

## Packages

| Folder | Package | What it does |
|---|---|---|
| `core` | `sera` | The `sera.Model` trait and its derive |
| `msgpack` | `sera_msgpack` | MessagePack, on Blood's own `msgpack` |
| `cbor` | `sera_cbor` | CBOR, on Blood's own `cbor` |
| `json` | `sera_json` | JSON, on Blood's own parser |
| `toml` | `sera_toml` | TOML, on Blood's own `toml` |
| `yaml` | `sera_yaml` | YAML, on Blood's own `yaml` |

Add the ones you need to `deps` in your `package.blood`:

```blood
Dep { name: "sera", source: .Git { url: "https://github.com/m-srk/sera", branch: "main", path: "core" } }
Dep { name: "sera_msgpack", source: .Git { url: "https://github.com/m-srk/sera", branch: "main", path: "msgpack" } }
Dep { name: "sera_json", source: .Git { url: "https://github.com/m-srk/sera", branch: "main", path: "json" } }
```

The other formats work the same way. `main` can change at any time. The latest release, v0.2.0, has JSON, MessagePack and CBOR, without TOML, YAML and most of the options below.

## What the derive covers

- **Types:** structs and enums made of integers, floats, `bool`, `str`, `Option`, `Box`, the collections below and other types that derive `sera.Model`, including types that contain themselves and generic ones such as `Page<T>`.
- **Collections:** `Vec`, `Set`, `BTreeSet`, `Map`, `OrderedMap` and `BTreeMap`, tuples of 2 to 8 items, and arrays of 1 to 16, 20, 24 or 32 items. Map keys are text or integers. For another key type, implement `sera.Key`.
- **Reading:** fields can come in any order, and unknown ones are skipped unless you use `deny_unknown_fields`. A missing `Option` is `.None`, and a missing field with a default gets that default. A repeated field fails.
- **Enums:** a variant without fields is its name. One with fields is a one-entry map from its name. `tag` changes that.

## Options

```blood
@derive(sera.Model)
@sera.Model(tag: "type", rename_all: "snake_case")
pub enum Event {
    Ping
    UserJoined {
        @sera.Model(put: put_id, take: take_id) id: std.Uuid
        @sera.Model(alias: "nick") name: str
        @sera.Model(omit_empty) roles: Vec<str>
    }
}
```

`.Ping` is `{"type":"ping"}` in JSON, and the other variant looks like `{"type":"user_joined","id":"..","name":".."}`.

| Option | Goes on | What it does |
|---|---|---|
| `rename: "x"` | field, variant | Uses another external name |
| `alias: "x"` | field, variant | Accepts one more name when reading |
| `rename_all: "camelCase"` | struct, enum | Changes the case of all field or variant names. Also `PascalCase`, `snake_case`, `SCREAMING_SNAKE_CASE`, `kebab-case`, `lowercase`, `UPPERCASE` |
| `rename_all_fields: ".."` | enum | The same for the fields inside variants |
| `tag: "type"` | enum | Puts the variant's name in a field, next to its other fields |
| `omit_empty` | `Option`, `str`, `Vec` or `Map` field | Leaves it out when it's empty |
| `flatten` | struct, tagged enum or `Map` field | Merges its fields into this type. A map takes every field that nothing else knows |
| `deny_unknown_fields` | struct, enum | Fails on a field the type doesn't have, such as a typo in a config file |
| `skip` | field | Never writes or reads it. Needs a default or an `Option` |
| `bytes` | `Vec<u8>` field | Binary data instead of a list of numbers |
| `put: f`, `take: g` | field | Uses your functions, for types that aren't yours |

Merging and refusing go together:

```blood
@derive(sera.Model)
pub struct Paging { pub page: u32, pub size: u32 = 20 }

@derive(sera.Model)
@sera.Model(deny_unknown_fields)
pub struct Search {
    pub query: str
    @sera.Model(flatten) pub paging: Paging
}
```

This reads `{"query":"x","page":2}`. With `"siez":50` added, it fails with ``expected a known field, found `siez` `` instead of quietly using 20.

The functions for `put` and `take` look like this:

```blood
fn put_id(x: std.Uuid, mut out: sera.Tape) { out.move_text("$x") }

fn take_id(mut c: sera.Cursor) -> std.Uuid from {} fails { sera.Bad } {
    let at = c.pos()
    let text = c.take_text()?
    try { std.Uuid.parse(text)? } catch { _ => fail sera.Bad { at, expected: "a UUID" } }
}
```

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

- `bytes` fields are lists of numbers in JSON, TOML and YAML. Only MessagePack and CBOR have a binary type here.
- No refined types, MessagePack timestamps or CBOR tags.
- `flatten` needs an enum to have `tag`, but the derive can't check that. Without it, reading can fail.
- If a merged field has the same name as another one, only the first is written.
- In an enum variant, a default has to be a plain literal.

## Format notes

- **JSON:** `sera_json` writes the same JSON as `@derive(std.Json)` for the types in the tests, and each can read the other's. It ignores `@std.Json(..)` options. If JSON is all you need, `std.Json` is the simpler choice.
- **TOML:** the value must be a struct or a map. TOML has no null, so a field that is `.None` is left out. Dates are read as text.
- **Integer keys** are numbers in MessagePack, CBOR and YAML, and text in JSON and TOML.
- **YAML:** aliases are expanded, up to a limit. A repeated key or a second document fails.

## Speed

Sera reads or writes a small record with six fields in about 0.1 to 0.2 microseconds as JSON, MessagePack or CBOR. Values pass through an in-memory list of tokens, so code written by hand for one format is faster. Skipping that step needs generic trait methods, which Blood doesn't have yet ([blood#1532](https://github.com/anomalyco/blood/issues/1532)). The [benchmarks](bench/README.md) have the details.

## Tests

    blood test --engine vm

[DESIGN.md](DESIGN.md#invariants) lists what Sera promises, such as "an integer is read exactly or refused, never wrapped". Property tests check those promises on random data. To search for longer, with the time given per test:

    blood test --engine vm --fuzz 30s tests/invariant_tests.blood tests/property_tests.blood

This came out of [anomalyco/blood#2881](https://github.com/anomalyco/blood/issues/2881), and the tests include its example byte for byte. Sera isn't an official Blood project.

## License

[MIT](LICENSE)

## Planned

Nothing here has a date. Ideas and bug reports are welcome in the [issues](https://github.com/m-srk/sera/issues).

- **More types:** refined types, and dates and times, including MessagePack timestamps and CBOR tags.
- **More enum layouts:** untagged, and with the tag and the content in two separate fields.
- **Bytes as text:** base64 or hex for `bytes` fields in JSON, TOML and YAML.
- **Pretty JSON**, for files that people read.
- **Faster reading and writing**, without the list of tokens in between. This waits for generic trait methods in Blood ([blood#1532](https://github.com/anomalyco/blood/issues/1532)).
- **Arrays of any length.** This waits for const generics in Blood ([blood#234](https://github.com/anomalyco/blood/issues/234)).
- **More formats** in their own packages, if people ask for them.
