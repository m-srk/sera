# Benchmarks

    blood bench bench

Microseconds to write or read 200 small orders with six fields each. The other side is hand-written code on the same `msgpack` and `cbor` packages, and `std.Json`. A test checks that both sides produce the same data.

| | Other | Sera | Sera takes |
|---|---|---|---|
| MessagePack, write | 4.3 | 15 | 3.5x as long |
| MessagePack, read | 32 | 48 | 1.5x |
| CBOR, write | 4.3 | 14 | 3.2x |
| CBOR, read | 56 | 75 | 1.4x |
| JSON, write | 23 | 53 | 2.3x |
| JSON, read | 26 | 61 | 2.3x |

Medians of seven runs with Blood 0.0.26 and Clang 18 in a Linux x86-64 virtual machine with two cores. Times on it vary by about 10% from run to run.

MessagePack and CBOR are written without the list of tokens, which halved their writing times. A record with a `flatten` field is still written from tokens: 200 of those (`merged_tests.blood`) take 63 microseconds to write as MessagePack and 60 as CBOR.

`sh .github/perf_check.sh` counts instructions and not time, so that it gives the same answer on every run. See the [README](../README.md#speed).
