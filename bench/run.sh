#!/bin/sh
# Compares this library with Go's pgx on the same four shapes: ZONTAN=/path/to/zontan sh bench/run.sh [runs] [image]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
zontan=${ZONTAN:?set ZONTAN to the zontan binary}
runs=${1:-5}
image=${2:-postgres:19-alpine}
w=${ZT_PG_LIB_BENCH_WORK:-$HOME/.cache/zontan-postgres-bench}
rm -rf "$w"
mkdir -p "$w"
cp "$here/setup.sql" "$here/pg_hba.conf" "$here/inside.py" "$w/"
(cd "$here/.." && "$zontan" build bench_postgres.zt --target linux-arm64 -o "$w/pg_lib")
(cd "$here/go" && GOOS=linux GOARCH=arm64 CGO_ENABLED=0 go build -o "$w/pg_go" .)
server=zt-pg-lib-bench-$$
trap 'docker rm -f $server >/dev/null 2>&1' EXIT
docker run -d --name $server -e POSTGRES_USER=bench -e POSTGRES_PASSWORD=bench -e POSTGRES_DB=bench -v "$w:/w" "$image" -c hba_file=/w/pg_hba.conf > /dev/null
until docker exec $server pg_isready -q -h 127.0.0.1 -U bench; do sleep 0.5; done
docker exec $server psql -q -U bench -d bench -v ON_ERROR_STOP=1 -f /w/setup.sql
echo "server: $(docker exec $server postgres --version)"
docker run --rm --network container:$server -v "$w:/w" zt-perf python3 /w/inside.py "$runs"
