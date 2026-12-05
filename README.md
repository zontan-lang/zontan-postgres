# postgres for Zontan

A PostgreSQL client (servers 14 to 19) for [Zontan](https://github.com/zontan-lang/zontan), written as ordinary user
code over `std.net`, `std.crypto`, `std.json` and `std.task` (no `std.native`). It has the API of `std.postgres`, kept
outside the standard library.

## Requires

A Zontan newer than the 0.1.0 release: the library uses `made_here` of `std.task`, which 0.1.0 does not have. It does
not compile with 0.1.0, and no public release has it yet.

## Use

Copy the `postgres/` directory next to your `main.zt` and import it by directory:

```
module main

import std.io (print)
import std.env (getenv)
import std.json (Json)
import postgres.postgres (connect_postgres, query, close_postgres)

fn main() -> Result[Unit, Str] uses io, env, net, rand, task {
    let db = connect_postgres(getenv("DATABASE_URL").ok_or("DATABASE_URL is not set")?)?
    let found = query(db, "select id from orders where region = $1", [JsonStr("eu")])?
    print("${found.rows.len()} orders")
    close_postgres(db)
    Ok(())
}
```

| Item | Meaning |
|---|---|
| `connect_postgres(url: Str) -> Result[Postgres, Str]` | connect and log in; `url` is `postgres://user:password@host:port/database?name=value` |
| `query(db, sql: Str, params: List[Json]) -> Result[QueryResult, Str]` | one statement; `$1`, `$2` are `params[0]`, `params[1]` |
| `run_script(db, sql: Str) -> Result[Unit, Str]` | every statement of `sql` in order, no parameters, results dropped |
| `transaction[T](db, work: fn() -> Result[T, Str]) -> Result[T, Str]` | commit when `work` returns `Ok`, roll back when it returns `Err` |
| `close_postgres(db) -> Unit` | end the session; later calls give `08003` |
| `QueryResult { columns, rows, affected }` | `rows[i]["name"]` is a `Json` |

`connect_postgres` uses `net`, `rand` and `task`; the other calls use `net` and `task`. A connection belongs to the
task that opened it: another task gets `08003`.

URL parameters, TLS, parameter and value types, and error texts follow
[the `std.postgres` page](https://github.com/zontan-lang/zontan/blob/v0.1.0/lib/doc/std.postgres.md), with
`close_postgres` in place of `close`.

## Check

Both scripts need Docker.

```
ZONTAN=/path/to/zontan sh oracle.sh
```

`oracle.sh` starts PostgreSQL 14 and 19 and compares values, parameters, authentication and TLS with what the server
itself reports. The module tests run with `zontan test postgres/postgres.zt`.

`sh bench/run.sh <zontan repository>` times the library against `std.postgres`; it also needs a `zt-perf` image with
`python3`.

## Speed

Measured 2026-12-05, Linux arm64 container, one CPU, median of 15 runs, time against `std.postgres` of the same build,
with a compiler that is not yet in a public release:

| | no `spawn` | program that calls `spawn` |
|---|---|---|
| point query | 1.01x | 1.01x |
| scan | 1.02x | 1.00x |
| insert | 1.02x | 1.02x |
| connect | 0.97x | 1.00x |

## Licence

Apache-2.0 WITH LLVM-exception, as Zontan. See `LICENSE`.
Copyright (c) 2026 Hưng Quang Nguyễn
