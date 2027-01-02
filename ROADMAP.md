# Sera: what can be added, and what can't yet

This list comes from reading the issues of [anomalyco/blood](https://github.com/anomalyco/blood) on 30 December 2026: every one labelled for packages, the standard library or the compiler, open and closed. A number such as `#2895` is a Blood issue. Most of these issues have no reactions and few comments, so each one is a single request and not proof of wide demand.

Nothing here has a date. Each table is in rough order of value.

## Can be added now

None of these needs a change in Blood.

| Feature | Asked for in | Notes |
|---|---|---|
| Dates and times | #7262, #2627, #451 | Text in JSON, TOML and YAML, a timestamp in MessagePack, tags 0 and 1 in CBOR. `std.time` can't parse years outside 1678 to 2262 (#2627). |
| Line and column in JSON errors | No issue yet | As for TOML: look the place up only when reading fails. |
| Tag and content in two fields | #2894 | `{"kind": "..", "data": ..}` |
| A variant for values the enum doesn't know | #333 | Like Serde's `other`. |
| Bytes as base64 or hex in text formats | #2892, #461 | Today a `bytes` field is a list of numbers there. |
| Pretty JSON | #3078 | For files that people read. |
| Leave out `false`, or any value equal to its default | #5888, #2883 | `omit_empty` covers `Option`, `str`, `Vec` and `Map` only. |
| Refuse unknown fields for one call | #2902 | Today it's set on the type. |
| Every error at once | #10064, #10916 | Reading stops at the first one today. |
| Errors that list the accepted names | #10067 | For a wrong variant or an unknown field. |
| An option to fail on NaN and infinity in JSON | #2885 | Today they're written as `null`, as `std.Json` does. |
| UUIDs, big integers and decimals as text | #10142, #10292, #9731 | Ready-made, so nobody has to write `put` and `take` for them. |
| A public value type | #2897 | The tape already is one. It needs a friendly face. |
| Reading a long list one item at a time | #2089 | One tape for each item, not one for the whole input. |
| A field that falls back when its value is wrong | #10076 | Lenient reading, one field at a time. |
| JSON Schema from a type | #9591, #10065, #10066, #2001 | The largest item here. OpenAPI (#2001) and TypeScript types (#2802) build on it. |
| More formats, each in its own package | #8595, #3252, #10362, #2581, #10070, #8529 | Blood's own literal syntax, XML, BSON, query strings, JSON with comments. A format package never sees the types, so anyone can write one. |

## Can't be added until Blood changes

| Feature | Waits for | Why |
|---|---|---|
| Reading without the list of tokens, and JSON without it | Generic trait methods, #1532 | A `take` that works for any format has to be generic over the format. Reading is about twice as slow as hand-written code until then. |
| Arrays of any length | Const generics, #234 (and #863) | Today: 1 to 16, 20, 24 and 32 items. |
| Refined types that aren't numbers, or are inside an `Option` or a `Vec` | #3465, #1999, #7899, #11904, #12813 | Blood refuses them inside `Option` and `Vec` in a derive, skips the impls written for them, and a refined `str` can't be checked without a trap. A number as a field's own type works. |
| Text borrowed from the input, without a copy | #652, and the rules for borrows in derives | The tape owns its text. |
| Line and column in YAML errors | #7190 | A YAML node doesn't know where it came from. |
| Quick compiles for structs with hundreds of fields | #8887, #8222 | The time is spent in Blood's ownership check and grows much faster than the number of fields: 3 seconds for 160, 36 for 300. |
| Knowing a field's default while deriving | No issue yet | A deriver only learns that a default exists, not what it is, unless it's a plain literal. So `omit_empty` and TOML's missing fields are checked when the program runs. |
| Better messages when a field's type has no `sera.Model` | #12374 | A deriver can't ask whether a type implements a trait. |
| Putting any of this into Blood itself | The main repo takes no outside pull requests | Sera stays a separate package. |

## Not planned

- **Protobuf.** Blood has a package for it.
- **Database rows, Parquet and Arrow.** Nobody asked for a typed mapping in the issues that were read.
- **A layout that's read in place, like rkyv** (#12212). It's a different design from a list of tokens.
- **Calling Python from Blood** (#6526). Other projects do it already, and it isn't serialization.

## Already there

These were asked for in Blood's `std.Json` or its format packages, and Sera has them: one definition for every format (#2881), TOML and YAML to and from structs (#11489, #12413, #444), tuples (#4024), sets and sorted maps (#7794), `skip` (#7795), functions for a single field (#2892), keeping unknown fields with `flatten` on a map (#2891), paths in errors (#2887), lines in TOML errors (#11489), untagged enums (#2895), a tagged enum that contains itself (#12462), type parameters with bounds and defaults (#968, #8502). `tests/reported_tests.blood` checks the ones that were bugs.
