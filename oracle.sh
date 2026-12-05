#!/bin/sh
set -eu

here=$(cd "$(dirname "$0")" && pwd)
zontan=${ZONTAN:?set ZONTAN to the zontan binary}
images=${ZT_PG_IMAGES:-"postgres:14-alpine postgres:19-alpine"}
w=${ZT_PG_ORACLE_WORK:-$HOME/.cache/zontan-postgres-oracle}
server=zt-pg-lib-oracle-$$
trap 'docker rm -f $server > /dev/null 2>&1' EXIT
rm -rf "$w"
mkdir -p "$w"

if ! docker info > /dev/null 2>&1; then
    echo "postgres oracle: Docker is not running" >&2
    exit 1
fi

cp "$here/oracle/setup.sql" "$here/oracle/pg_hba.conf" "$w/"
printf 'basicConstraints=CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\nsubjectAltName=DNS:localhost\n' > "$w/server.ext"
openssl req -x509 -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout "$w/ca.key" -out "$w/ca.crt" -days 2 \
    -subj "/CN=Zontan Postgres Oracle CA" -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" 2> /dev/null
openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout "$w/server.key" -out "$w/server.csr" -subj "/CN=localhost" 2> /dev/null
openssl x509 -req -in "$w/server.csr" -CA "$w/ca.crt" -CAkey "$w/ca.key" -set_serial 2 -days 2 -extfile "$w/server.ext" -out "$w/server.crt" 2> /dev/null
chmod -R a+rX "$w"

(cd "$here" && "$zontan" build oracle_postgres.zt -o "$w/oracle")
for image in $images; do
    docker rm -f $server > /dev/null 2>&1 || true
    docker run -d --name $server -p 127.0.0.1::5432 -e POSTGRES_USER=oracle -e POSTGRES_PASSWORD=oracle -e POSTGRES_DB=oracle -v "$w:/w" --entrypoint sh "$image" -c \
        'mkdir -p /tls && cp /w/server.crt /w/server.key /tls/ && chown -R postgres /tls && chmod 600 /tls/server.key && exec docker-entrypoint.sh postgres -c hba_file=/w/pg_hba.conf -c ssl_cert_file=/tls/server.crt -c ssl_key_file=/tls/server.key' > /dev/null
    until docker exec $server pg_isready -q -h 127.0.0.1 -U oracle; do sleep 0.5; done
    sleep 1
    docker exec $server psql -q -U oracle -d oracle -v ON_ERROR_STOP=1 -f /w/setup.sql > /dev/null
    port=$(docker port $server 5432/tcp | head -1 | sed 's/.*://')
    echo "server: $(docker exec $server postgres --version)"
    "$w/oracle" "127.0.0.1:$port" "$w/ca.crt"
done
