# Sera: design

Describe a type once, and any format package can read and write it. The spec is [issue #2881](https://github.com/anomalyco/blood/issues/2881). Its author isn't on the Blood team, and the team hasn't endorsed it.

## Why it isn't a copy of Serde

Serde relies on methods that are generic over the format. Blood's guide says it has "No `dyn`, associated types or generic trait methods", so that split can't be written today.

Sera puts a small concrete layer in the middle:

    your type  <->  Tape (flat list of tokens)  <->  bytes

- `sera.Model` is the trait a type implements. It only knows about tokens.
- A format package only translates tokens to and from bytes. It never sees your type.

**The cost:** every value is copied through the tape, so Sera will be slower than a codec written for one format. We should measure that before claiming anything about speed. If Blood gains generic trait methods, the tape could go.

## Token rules

| Token | Meaning |
|---|---|
| `Nil`, `Bool`, `F32`, `F64`, `Text` | As named |
| `Uint` / `Int` | Non-negative / negative, so each integer has one form |
| `Bytes` | Binary data, never the same as a `Seq` of `u8` |
| `Seq(n)` / `Map(n)` | Header, followed by `n` items or `n` key-value pairs |

Reading ignores unknown fields, fails on repeated ones, and treats a missing `Option` as `.None`.

## Loose formats

JSON can't tell binary data from a list of numbers, or `1` from `1.0`. Its reader uses `Tape.loose()`, which lets a type ask for binary data or a float and accept those. MessagePack and CBOR stay strict.

## The derive

`@derive(sera.Model)` (`core/derive.blood`) writes a map of the fields, and a loop that reads them back in any order. It refuses mistakes at compile time, such as two fields with one external name.

## Open questions

1. **Errors:** `sera.Bad` gives a token index. Users will want a field path or byte offset.
2. **Extension types:** MessagePack timestamps and CBOR tags are refused for now.
3. **Half floats:** a CBOR 16-bit float is read as `F64`.

## Next

1. Benchmark against direct `msgpack` and `cbor` calls.
2. Say where in the data an error is.
