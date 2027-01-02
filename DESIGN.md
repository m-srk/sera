# Sera: design

## Architecture

    your type  <->  Tape (flat list of tokens)  <->  bytes

- **`sera.Model`** is the trait a type implements. `put` writes the type's tokens to a `Tape`, and `take` reads them back from a `Cursor`.
- **A format package** translates tokens to and from bytes. It never sees the type.

Serde has no layer in the middle, because its methods are generic over the format. Blood has no generic trait methods ([blood#1532](https://github.com/anomalyco/blood/issues/1532)), so `put` and `take` need a concrete type to work with, and that's the tape.

**Cost:** through the tape, writing takes about 2 to 6 times as long as code written for one format, and reading about 1.5 to 2.5 times ([benchmarks](bench/README.md)). With generic trait methods, the tape could go.

## Writing without the tape

MessagePack and CBOR are written without it. `sera.Model` has a fourth method, `write`, which gives each value straight to a `sera.Writer`, and the `Writer` holds Blood's own `msgpack` or `cbor` writer. This is why `core` depends on those two packages. The derive writes `write` next to `put`, and it takes about half the time.

`write` has a default that calls `put` and writes the tokens, so nothing has to have a `write` of its own. Three things don't:

- **A type with `flatten` fields.** Merging has to see all of its tokens.
- **A field with its own `put` function.** The function writes to a tape.
- **A hand-written type** that leaves `write` out.

Each is written from tokens where it stands, and what's around it is still written directly. JSON, TOML and YAML are written from tokens as a whole, and reading always goes through the tape.

## Tokens

| Token | Meaning |
|---|---|
| `Nil`, `Bool`, `F32`, `F64`, `Text` | As named |
| `Uint` / `Int` | Non-negative / negative, so each integer has one form |
| `Bytes` | Binary data, never the same as a `Seq` of `u8` |
| `Seq(n)` / `Map(n)` | Header, followed by `n` items or `n` key-value pairs |

Reading ignores unknown fields (unless `deny_unknown_fields` is set), and fails on repeated ones. A missing field gets its default, or `.None` if it's an `Option`, and otherwise fails.

## Nulls that can be left out

TOML has no null, so `sera_toml` leaves a `.None` out. That's only right if reading gives the `.None` back. A field with another default would get that default, and a map would lose the key.

A deriver can't see what a default is, so the tape counts. The derive writes a `.None` in an `Option` field without a default with `Tape.put_gap`, because that field is read as `.None` when it's missing. If `sera_toml` leaves out more nulls than the tape counted, it reads back what it built and fails unless every `.None` is there again. A type without such nulls never pays for the check.

## Loose formats

JSON can't tell binary data from a list of numbers, or `1` from `1.0`. TOML and YAML have similar gaps. Their readers use `Tape.loose()`. On a loose tape, a type that wants binary data takes a list of numbers, one that wants a float takes an integer, and an integer map key takes text. MessagePack and CBOR stay strict.

## The derive

`@derive(sera.Model)` (`core/derive.blood`) writes a map of the fields, and a loop that reads them back in any order. It refuses mistakes at compile time, such as two fields with one external name.

The loop's body is a flat list: one check for each field, and a field that matches ends the turn. An enum is read the same way, with one check for each variant. Nested checks would be as deep as the type is wide, and Blood limits how deep an expression can go. `tests/wide_tests.blood` has a struct with 170 fields and an enum with 520 variants.

A type with `flatten` fields sets aside the fields it doesn't know while it reads. Each merged field then takes what it knows from those. What nobody took is skipped, refused, or passed up if the type is itself being merged.

With `untagged`, the derive works out at compile time which kind of value each variant is written as, and refuses two of one kind. Reading looks at the next token and goes straight to its variant. Serde tries each variant in order until one fits, so a variant can hide the ones after it, and an error can't say what was wrong. Here the variant is known before anything inside it is read.

## Lines in TOML errors

`Bad.at` is the index of a token, and a token doesn't know where it came from. Keeping that for each one would cost every document, and nearly all of them are read without an error. So `sera_toml` looks only when reading fails. It counts through the parsed document to turn the index into an address, such as item 1 of `fruits`, then `name`. Then it parses the text again with Blood's syntax tree, which knows where everything is, and finds the address there (`toml/place.blood`).

Fields that were set aside for `flatten` remember the index they had, so their errors find the right line too.

## Limits

A field can have limits: `min` and `max` on a number, `min_len` and `max_len` on text, and `min_items` and `max_items` on a `Vec`. They also go on an `Option` of one of these.

The check looks at the next token before the field is read, so one check covers all five formats, and the failure points at that token. Null and a token of another kind pass it, and reading then gives `.None` or the usual failure. A type without limits gets the same code as before.

What it doesn't do:

- **Rules run only when reading.** Writing a value that breaks one works, and reading it back fails. So invariant 1 holds only for values that keep their rules.
- **Only some defaults are checked.** One that breaks the field's own rule doesn't compile if it's a plain literal. Blood shows a deriver nothing of any other, such as `-6` or a list, so a missing field can still get a default that breaks the rule.
- **The check doesn't know the field's type.** An integer field that's given `9.5` is told about its range if `9.5` is outside it, and that it needs an integer if not.

A field with limits is read by one call, such as `sera.internal.fill_number`, which refuses a repeat, checks and reads. As three calls in the derived code, a struct with 75 such fields took 72 seconds to compile instead of 12.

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
| 21 | MessagePack and CBOR written without the tape are the bytes that the tokens give | `tests/direct_tests.blood` |
| 22 | In YAML, text that any YAML reader could take for a number, a date, a bool or a null is quoted, and comes back as text | I |
| 23 | A YAML number is never read as text. A plain integer too wide for 64 bits is a float | I |
| 24 | TOML leaves a `.None` out only if reading gives it back, and fails otherwise | I |
| 25 | An error about a value in TOML has the line and column where that value starts | `tests/line_tests.blood` |
| 26 | A value of an enum with `untagged` is read back as the same variant, in every format | `tests/untagged_tests.blood` |
| 27 | A value with limits, such as `min` or `max_len`, is read if it's inside them, and refused otherwise. NaN is in no range | `tests/limit_tests.blood`, and examples in `tests/rules_tests.blood` |

**Exceptions:**

- JSON has no NaN or infinity. They're written as `null`, as `std.Json` does, so 1 and 17 leave them out.
- `Option<Option<T>>` can't tell its two empty values apart.
- Limits such as `min` only check what's read, so 1 and 7 don't hold for a value that the program set outside them. They hold for a refined type, which can't have such a value.

## Format details

- MessagePack extension types, timestamps included, and CBOR tags are refused.
- A CBOR 16-bit float is read as `F64`.
