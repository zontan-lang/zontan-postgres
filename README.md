# postgres for Zontan

A PostgreSQL client (servers 14 to 19) for [Zontan](https://github.com/zontan-lang/zontan), written as ordinary user
code over `std.net`, `std.crypto`, `std.json` and `std.task` (no `std.native`). It was `std.postgres` of Zontan 0.1.0
and left the standard library after it; the API is the same, with `close_postgres` in place of `close`.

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

URL parameters, TLS, parameter and value types, errors and transactions: [doc/postgres.md](doc/postgres.md).

## Check

Both scripts need Docker.

```
ZONTAN=/path/to/zontan sh oracle.sh
```

`oracle.sh` starts PostgreSQL 14 and 19 and compares values, parameters, authentication and TLS with what the server
itself reports; `oracle.sh --mutants` checks that four planted bugs are caught. The module tests run with
`zontan test postgres/postgres.zt`.

`ZONTAN=/path/to/zontan sh bench/run.sh` times the library against Go's pgx (`bench/go`, needs Go); it also needs a
`zt-perf` image with `python3`.

## Speed

Measured 2026-12-05 against Go's [pgx](https://github.com/jackc/pgx) v5 with `bench/run.sh`: PostgreSQL 19.0, Linux
arm64 container, `ZONTAN_CPUS=1`, median of 15 runs, with a compiler that is not yet in a public release.

| shape | library | pgx | library / pgx |
|---|---|---|---|
| point query | 1219 ms | 1205 ms | 1.01x |
| scan (200,000 rows x 6 columns) | 127 ms | 61 ms | 2.09x |
| insert | 1027 ms | 1012 ms | 1.01x |
| connect | 319 ms | 409 ms | 0.78x |

Client CPU 743 ms against 1407 ms; peak memory 126 MB against 14 MB. The scan is slower and larger because each row
is a `Map[Str, Json]` built from the server's text, while pgx reads binary values into typed variables.

## Licence

Apache-2.0 WITH LLVM-exception, as Zontan. See `LICENSE`.
Copyright (c) 2026 Hưng Quang Nguyễn
