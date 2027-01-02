<div align="center">

# Sera

[![HOL Blood scan](https://img.shields.io/endpoint?url=https%3A%2F%2Fhol.org%2Fapi%2Fregistry%2Fbadges%2Fblood%2Fawesome-sera)](https://hol.org/registry/blood-lang/awesome-sera/trust?utm_source=hol_marketplace&utm_medium=blood_badge&utm_campaign=blood&utm_content=awesome-sera&utm_term=awesome_blood)

**Describe a Blood type once. Read and write it as JSON, TOML, YAML, MessagePack or CBOR.**

[![CI](https://github.com/m-srk/sera/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/m-srk/sera/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/m-srk/sera?color=b3261e)](https://github.com/m-srk/sera/releases/latest)
[![Blood 0.0.30](https://img.shields.io/badge/Blood-0.0.30-b3261e)](https://github.com/anomalyco/blood)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

[Quick start](#quick-start) · [Options](#options) · [Errors](#errors) · [Limits](#limits) · [Design](DESIGN.md) · [Planned](#planned) · [Roadmap](ROADMAP.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/sera-dark.svg">
  <img src="assets/sera-light.svg" width="760" alt="One Blood struct on the left goes through Sera and comes out as JSON, TOML, YAML, MessagePack and CBOR on the right">
</picture>

</div>

## Why Sera

- **One description.** Field names, defaults and rules live on the type, and every format follows them.
- **Errors that say where.** `shapes[1].Circle.center.y: expected a signed integer in range, found null`. In TOML, with the line and column too.
- **The options you'd expect from Serde.** Rename, alias, default, skip, flatten, tagged and untagged enums, limits and strict mode.
- **Real binary data.** A `bytes` field is binary in MessagePack and CBOR, not a list of numbers.
- **Tested on its promises.** [27 invariants](DESIGN.md#invariants), 25 of them checked on random data.
- **Open to new formats.** A format is a separate package that never needs to know your types.

> [!WARNING]
> Sera and Blood are both early. Expect breaking changes between versions.

## Quick start

You need [Blood](https://github.com/anomalyco/blood) 0.0.30. In a new folder, save this as `package.blood`, with only the formats you want:

```blood
Package {
    name: "app"
    version: "0.1.0"
    caps: []
    deps: [
        Dep { name: "sera", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "core" } }
        Dep { name: "sera_json", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "json" } }
        Dep { name: "sera_toml", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "toml" } }
        Dep { name: "sera_yaml", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "yaml" } }
        Dep { name: "sera_msgpack", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "msgpack" } }
        Dep { name: "sera_cbor", source: .Git { url: "https://github.com/m-srk/sera", tag: "v0.4.0", path: "cbor" } }
    ]
}
```

And this as `server_tests.blood`:

```blood
namespace app

@derive(sera.Model)
pub struct Server {
    pub host: str
    pub port: u16 = 8080
    pub tags: Vec<str> = []
}

test "one type, every format" {
    let server = sera_toml.decode<Server>("host = \"example.com\"\ntags = [\"eu\"]")?
    assert server.port == 8080
    assert sera_json.encode(server)? == "{\"host\":\"example.com\",\"port\":8080,\"tags\":[\"eu\"]}"

    let yaml = sera_yaml.encode(server)?
    let packed = sera_msgpack.encode(server)?
    let cbor = sera_cbor.encode(server)
    assert sera_yaml.decode<Server>(yaml)?.host == "example.com"
    assert sera_msgpack.decode<Server>(packed)?.host == "example.com"
    assert sera_cbor.decode<Server>(cbor)?.host == "example.com"
}
```

Then fetch the packages and run it:

```sh
blood pkg lock
blood test
```

CI follows these steps on Linux and macOS, so they should work for you too. If they don't, please [open an issue](https://github.com/m-srk/sera/issues).

### With a coding agent

[A skill](skills/sera/SKILL.md) teaches Claude Code, Codex and other agents to install and use Sera:

```sh
npx skills add m-srk/sera
```

Without Node.js, paste this to your agent:

```text
Read https://raw.githubusercontent.com/m-srk/sera/main/skills/sera/SKILL.md and use it to add Sera to this project.
```

## Packages

| Package | Folder | What it does |
|---|---|---|
| `sera` | `core` | The `sera.Model` trait and its derive |
| `sera_json` | `json` | JSON, on Blood's own parser |
| `sera_toml` | `toml` | TOML, on Blood's own `toml` |
| `sera_yaml` | `yaml` | YAML, on Blood's own `yaml` |
| `sera_msgpack` | `msgpack` | MessagePack, on Blood's own `msgpack` |
| `sera_cbor` | `cbor` | CBOR, on Blood's own `cbor` |

## What the derive covers

- **Types:** structs and enums made of integers, floats, `bool`, `str`, `Option`, `Box`, the collections below and other types that derive `sera.Model`, including types that contain themselves and generic ones such as `Page<T>`.
- **Collections:** `Vec`, `Set`, `BTreeSet`, `Map`, `OrderedMap` and `BTreeMap`, tuples of 2 to 8 items, and arrays of 1 to 16, 20, 24 or 32 items. Map keys are text or integers. For another key type, implement `sera.Key`.
- **Reading:** fields can come in any order, and unknown ones are skipped unless you use `deny_unknown_fields`. A missing `Option` is `.None`, and a missing field with a default gets that default. A repeated field fails.
- **Enums:** a variant without fields is its name. One with fields is a one-entry map from its name. `tag` and `untagged` change that.
- **Refined types:** a field can have a type such as `type Percent = u8 where self <= 100`, if it's a number. Blood doesn't allow one inside an `Option` or a `Vec` in a derive yet, so use `min` and `max` there.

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
| `untagged` | enum | Writes a variant as its value alone. See [below](#untagged-enums) |
| `min: 1`, `max: 64` | number | Refuses a number outside these limits when reading |
| `min_len: 1`, `max_len: 80` | `str` field | The same for the number of characters |
| `min_items: 1`, `max_items: 3` | `Vec` field | The same for the number of items |
| `omit_empty` | `Option`, `str`, `Vec` or `Map` field | Leaves it out when it's empty |
| `flatten` | struct, tagged enum or `Map` field | Merges its fields into this type. A map takes every field that nothing else knows |
| `deny_unknown_fields` | struct, enum | Fails on a field the type doesn't have, such as a typo in a config file |
| `skip` | field | Never writes or reads it. Needs a default or an `Option` |
| `bytes` | `Vec<u8>` field | Binary data instead of a list of numbers |
| `put: f`, `take: g` | field | Uses your functions, for types that aren't yours |

`untagged`, the limits, refined types and the lines in TOML errors are newer than 0.4.0. Until the next release, they're only on `main`: put `branch: "main"` in place of `tag: "v0.4.0"`.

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

### Untagged enums

For a config field that can be a plain value or a table:

```blood
@derive(sera.Model)
@sera.Model(untagged, deny_unknown_fields)
pub enum Source { Path(str), Full { path: str, rev: Option<str> } }
```

This reads `dep = "../dep"` and `dep = { path = "../dep", rev = "1" }`, and writes text or a table again.

The kind of value picks the variant: a bool, an integer, a float, text, a sequence or a map. Two variants of the same kind don't compile, so their order never matters, and reading never has to guess. That also keeps errors exact. With `paht` in the table above, you get ``expected a known field, found `paht` ``, not "no variant fits".

Each variant holds one value or named fields. An integer goes to a float variant if there's none for integers.

### Limits

The limits, such as `min` and `max_len`, are inclusive, take whole numbers, and also go on an `Option`. They check what's read. They don't stop a program from setting another value and writing it, and then reading it back fails. For a limit on a number that always holds, use a refined type, such as `type Port = u16 where self >= 1`.

### Your own functions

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

From TOML, it starts with the line and column:

    line 7 col 13: engines["fast"].timeout_s: expected an unsigned integer in range, found text

For an unknown field, that's its name. For a missing one, it's the header of its table, and a field that's missing from the top of the document has no line. `sera.Bad` has them as `line` and `col`, which are 0 when they aren't known.

```blood
let order = try { sera_json.decode<Order>(text)? } catch {
    std.json.Bad { at, .. } => fail Oops { why: "broken JSON at byte $at" },
    e => fail Oops { why: e.message() },
}
```

To name the error of another format, such as `toml.Error`, add its package to `deps`: `Dep { name: "toml", source: .Blood }`.

## Limits

- `bytes` fields are lists of numbers in JSON, TOML and YAML. Only MessagePack and CBOR have a binary type here.
- No MessagePack timestamps or CBOR tags.
- Refined types have to be numbers, and can't be inside an `Option` or a `Vec`.
- Only TOML errors have a line and column.
- `untagged` takes a struct for a map. If you wrote its `sera.Model` by hand to be something else, reading fails.
- `flatten` needs an enum to have `tag`, but the derive can't check that. Without it, reading can fail.
- If a merged field has the same name as another one, only the first is written.
- In an enum variant, a default has to be a plain literal.
- A struct with hundreds of fields is slow to compile: about 3 seconds for 160 fields and 36 for 300. The time goes to Blood's ownership check.

## Format notes

- **JSON:** `sera_json` writes the same JSON as `@derive(std.Json)` for the types in the tests, and each can read the other's. It ignores `@std.Json(..)` options. If JSON is all you need, `std.Json` is the simpler choice.
- **TOML:** the value must be a struct or a map. TOML has no null, so a field that is `.None` is left out. Writing fails if that `.None` wouldn't be read back: in a field whose default is something else, or as a value in a map. Dates are read as text.
- **Integer keys** are numbers in MessagePack, CBOR and YAML, and text in JSON and TOML.
- **YAML:** aliases are expanded, up to a limit. A repeated key or a second document fails. Text that some YAML reader would take for a number, a date or a bool is written in quotes. A plain integer too wide for 64 bits is read as a float.

## Speed

Sera reads or writes a small record with six fields in about 0.1 to 0.3 microseconds as JSON, MessagePack or CBOR. MessagePack and CBOR are written straight from the type. Everything else passes through an in-memory list of tokens: reading, and writing JSON, TOML and YAML. That's why code written by hand for one format is faster. Skipping the list everywhere needs generic trait methods, which Blood doesn't have yet ([blood#1532](https://github.com/anomalyco/blood/issues/1532)). The [benchmarks](bench/README.md) have the details.

CI also guards speed: `sh .github/perf_check.sh` counts the CPU instructions each format takes and fails if one grows by more than 3% over [its baseline](perf/baseline-x86_64.txt). It needs Linux and valgrind.

## Tests

    blood test --engine vm

[DESIGN.md](DESIGN.md#invariants) lists what Sera promises, such as "an integer is read exactly or refused, never wrapped". Property tests check those promises on random data. To search for longer, with the time given per test:

    blood test --engine vm --fuzz 30s tests/invariant_tests.blood tests/property_tests.blood

## Contributing

Bug reports, ideas and pull requests are welcome. For a bug, the type and the input that went wrong are the most useful things to include. A new feature should come with its invariant in [DESIGN.md](DESIGN.md#invariants) and a test for it.

## License

[MIT](LICENSE). Sera isn't an official Blood project.

## Planned

Nothing here has a date. [ROADMAP.md](ROADMAP.md) has the longer list, with what can't be built until Blood changes.

- **More types:** dates and times, including MessagePack timestamps and CBOR tags.
- **Another enum layout,** with the tag and the content in two separate fields.
- **Bytes as text:** base64 or hex for `bytes` fields in JSON, TOML and YAML.
- **Pretty JSON**, for files that people read.
- **Faster reading, and faster JSON,** without the list of tokens in between. MessagePack and CBOR are already written without it. The rest waits for generic trait methods in Blood ([blood#1532](https://github.com/anomalyco/blood/issues/1532)).
- **Arrays of any length.** This waits for const generics in Blood ([blood#234](https://github.com/anomalyco/blood/issues/234)).
- **More formats** in their own packages, if people ask for them.
