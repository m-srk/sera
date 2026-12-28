# Benchmarks

    blood bench bench

Microseconds to write or read 200 small orders with six fields each. The other side is hand-written code on the same `msgpack` and `cbor` packages, and `std.Json`. A test checks that both sides produce the same data.

| | Other | Sera | Sera takes |
|---|---|---|---|
| MessagePack, write | 3.2 | 17 | 5.4x as long |
| MessagePack, read | 16 | 34 | 2.2x |
| CBOR, write | 4.2 | 19 | 4.4x |
| CBOR, read | 25 | 44 | 1.8x |
| JSON, write | 17 | 32 | 1.9x |
| JSON, read | 17 | 41 | 2.4x |

Medians from Blood 0.0.25 and Clang 18 in a Linux arm64 virtual machine on an Apple silicon Mac.
