# Sera: design

Describe a type once, and any format package can read and write it. The spec is [issue #2881](https://github.com/anomalyco/blood/issues/2881). Its author isn't on the Blood team, and the team hasn't endorsed it.

## Why it isn't a copy of Serde

Serde relies on methods that are generic over the format. Blood's guide says it has "No `dyn`, associated types or generic trait methods", so that split can't be written today.

Sera puts a small concrete layer in the middle:

    your type  <->  Tape (flat list of tokens)  <->  bytes

- `sera.Model` is the trait a type implements. It only knows about tokens.
- A format package only translates tokens to and from bytes. It never sees your type.

**The cost:** every value goes through the tape, so writing takes about 2 to 5 times as long as code written for one format, and reading about 2 times. `bench` has the numbers. If Blood gains generic trait methods ([blood#1532](https://github.com/anomalyco/blood/issues/1532)), the tape could go.

## Token rules

| Token | Meaning |
|---|---|
| `Nil`, `Bool`, `F32`, `F64`, `Text` | As named |
| `Uint` / `Int` | Non-negative / negative, so each integer has one form |
| `Bytes` | Binary data, never the same as a `Seq` of `u8` |
| `Seq(n)` / `Map(n)` | Header, followed by `n` items or `n` key-value pairs |

Reading ignores unknown fields (unless `deny_unknown_fields` is set), fails on repeated ones, and treats a missing `Option` as `.None`.

## Loose formats

JSON can't tell binary data from a list of numbers, or `1` from `1.0`. TOML and YAML have similar gaps. Their readers use `Tape.loose()`, which lets a type ask for binary data or a float and accept those. MessagePack and CBOR stay strict.

## The derive

`@derive(sera.Model)` (`core/derive.blood`) writes a map of the fields, and a loop that reads them back in any order. It refuses mistakes at compile time, such as two fields with one external name.

A type with `flatten` fields sets aside the fields it doesn't know while it reads. Each merged field then takes what it knows from those. What nobody took is skipped, refused, or passed up if the type is itself being merged.

## Invariants

What has to hold for every value and every input. Unless it says otherwise, each one has a property test: `P` is `tests/property_tests.blood`, `I` is `tests/invariant_tests.blood`, where the test's name starts with the number.

| # | Invariant | Test |
|---|---|---|
| 1 | A value that's written and read back is the same, in every format. NaN stays NaN, but its payload bits can change | P |
| 2 | JSON output is the same as `std.Json`'s for the types that both support | P |
| 3 | `put` writes exactly one whole value. Non-negative integers are always `Uint`, and negative ones `Int` | I |
| 4 | Writing what was read gives the same bytes again | I |
| 5 | The order of fields doesn't matter when reading | I |
| 6 | An unknown field, whatever is in it, doesn't change the result | I |
| 7 | With `deny_unknown_fields`, any unknown field fails, and everything the type writes is still read | I |
| 8 | A repeated field fails | I |
| 9 | A missing field is `.None`, its default or a failure, and nothing else | I |
| 10 | An integer is read exactly or refused. It never wraps | I |
| 11 | An error's path is exactly where the problem is | I |
| 12 | In JSON, MessagePack and CBOR, input that's cut short or has something after it fails | I |
| 13 | Damaged or random input fails or reads. It never traps | P |
| 14 | Up to 128 levels of nesting are read, and more fail | I |
| 15 | Fields merged by `flatten` are the same bytes as fields written in place | I |
| 16 | A merged map never repeats a name, and a field that comes before it wins | I |
| 17 | A value can go through all five formats in turn and stay the same | I |
| 18 | TOML refuses null and integers above `std.i64.MAX`, and changes nothing silently | I |
| 19 | YAML aliases can't add more than 100,000 values | Example in `config_tests` |
| 20 | The derive refuses options that can't work, such as two fields with one external name | By hand: a test can't contain code that doesn't compile |

**Exceptions:**

- JSON has no NaN or infinity. They're written as `null`, as `std.Json` does, so 1 and 17 leave them out.
- `Option<Option<T>>` can't tell its two empty values apart.
- TOML and YAML text that's cut short can still be valid, so 12 leaves them out.

A new feature should come with its invariant here. To see whether a test is any good, break the code on purpose and check that it fails.

## Open questions

1. **Extension types:** MessagePack timestamps and CBOR tags are refused for now.
2. **Half floats:** a CBOR 16-bit float is read as `F64`.
