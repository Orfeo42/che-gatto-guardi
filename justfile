set dotenv-load
set shell := ["bash", "-euo", "pipefail", "-c"]

up: check-env && garage-bootstrap
    docker compose up -d --wait

down:
    docker compose down

check-env:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ ! -f .env ]]; then
        echo ".env is missing: run 'cp .env.example .env'" >&2
        exit 1
    fi

garage-bootstrap:
    #!/usr/bin/env bash
    set -euo pipefail
    access_key_id="{{ env('S3_ACCESS_KEY_ID') }}"
    secret_access_key="{{ env('S3_SECRET_ACCESS_KEY') }}"
    bucket="{{ env('S3_BUCKET') }}"
    test_bucket="${bucket}{{ test_bucket_suffix }}"
    zone="dev"
    capacity="1G"
    wait_attempts=30
    wait_seconds=2

    garage=(docker compose exec -T garage /garage)

    node_ready=false
    for ((attempt = 1; attempt <= wait_attempts; attempt++)); do
        if "${garage[@]}" status >/dev/null 2>&1; then
            node_ready=true
            break
        fi
        sleep "${wait_seconds}"
    done
    if [[ "${node_ready}" != true ]]; then
        echo "garage did not answer in time" >&2
        exit 1
    fi

    layout="$("${garage[@]}" layout show 2>/dev/null)"
    if [[ "${layout}" == *"Current cluster layout version: 0"* ]]; then
        node_id="$("${garage[@]}" node id -q 2>/dev/null)"
        "${garage[@]}" layout assign -z "${zone}" -c "${capacity}" "${node_id}"
        "${garage[@]}" layout apply --version 1
    fi

    if ! "${garage[@]}" key info "${access_key_id}" >/dev/null 2>&1; then
        "${garage[@]}" key import --yes -n "${bucket}-key" "${access_key_id}" "${secret_access_key}"
    fi

    for name in "${bucket}" "${test_bucket}"; do
        if ! "${garage[@]}" bucket info "${name}" >/dev/null 2>&1; then
            "${garage[@]}" bucket create "${name}"
        fi
        "${garage[@]}" bucket allow --read --write --key "${access_key_id}" "${name}"
    done

test_db_suffix := "_test"
test_bucket_suffix := "-test"

test: test-backend test-app test-worker

[working-directory: 'backend']
test-backend pkgs="./...":
    go test -short {{ pkgs }}

test-db: check-env && (_migrate (env('POSTGRES_DB') + test_db_suffix) "up")
    #!/usr/bin/env bash
    set -euo pipefail
    test_db="{{ env('POSTGRES_DB') }}{{ test_db_suffix }}"
    psql=(docker compose exec -T -e PGPASSWORD="${POSTGRES_PASSWORD}" postgres)
    "${psql[@]}" dropdb -U "${POSTGRES_USER}" --if-exists --force "${test_db}"
    "${psql[@]}" createdb -U "${POSTGRES_USER}" "${test_db}"

[working-directory: 'backend']
test-integration pkgs="./...": garage-bootstrap test-db
    #!/usr/bin/env bash
    set -euo pipefail
    export POSTGRES_DB="${POSTGRES_DB}{{ test_db_suffix }}"
    export S3_BUCKET="${S3_BUCKET}{{ test_bucket_suffix }}"
    export PGHOST="${POSTGRES_HOST}" PGPORT="${POSTGRES_PORT}" PGUSER="${POSTGRES_USER}" PGPASSWORD="${POSTGRES_PASSWORD}" PGDATABASE="${POSTGRES_DB}" PGSSLMODE=disable
    go test -count=1 -p 1 {{ pkgs }}

[working-directory: 'app']
test-app:
    fvm flutter test

[working-directory: 'app']
test-worker:
    node --test 'test/web/*.test.mjs'

lint: lint-backend lint-app

[working-directory: 'backend']
lint-backend pkgs="./...":
    golangci-lint run {{ pkgs }}

[working-directory: 'app']
lint-app:
    fvm flutter analyze

redocly_version := "2.97.0"

lint-api:
    npx --yes @redocly/cli@{{redocly_version}} lint api/openapi.yaml --config api/redocly.yaml

generate-api: generate-api-go generate-api-dart

[working-directory: 'backend']
generate-api-go:
    go tool oapi-codegen -config internal/api/oapi-codegen.yaml ../api/openapi.yaml

[working-directory: 'backend']
generate-mocks:
    go generate ./...

[working-directory: 'app/packages/cgg_api']
generate-api-dart:
    rm -rf lib/generated
    fvm dart pub get
    fvm dart run swagger_parser
    fvm dart run build_runner build

migrate: (_migrate env('POSTGRES_DB') "up")

migrate-down: (_migrate env('POSTGRES_DB') "down-to 0")

migrate-status: (_migrate env('POSTGRES_DB') "status")

[private]
[working-directory: 'backend']
_migrate database action: check-env
    @PGHOST="${POSTGRES_HOST}" PGPORT="${POSTGRES_PORT}" PGUSER="${POSTGRES_USER}" PGPASSWORD="${POSTGRES_PASSWORD}" PGDATABASE="{{ database }}" PGSSLMODE=disable go tool goose -dir migrations postgres "" {{ action }}

sqlc_version := "1.31.1"

[working-directory: 'backend']
run-api: check-env
    go run ./cmd/api

[working-directory: 'backend']
seed: check-env
    go run ./cmd/api seed

[working-directory: 'backend']
generate-sql:
    docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/src" -w /src sqlc/sqlc:{{sqlc_version}} generate

web_port := "8090"
api_base_url := "http://localhost:8080/api/v1"
android_emulator_api_base_url := "http://10.0.2.2:8080/api/v1"

[working-directory: 'app']
run-app-web:
    fvm flutter run -d web-server --web-port {{ web_port }} --dart-define=API_BASE_URL={{ api_base_url }}

[working-directory: 'app']
run-app-android:
    fvm flutter run -d android --dart-define=API_BASE_URL={{ android_emulator_api_base_url }}

seed-cluster context namespace="che-gatto-guardi" release="che-gatto-guardi":
    kubectl --context {{ context }} -n {{ namespace }} exec deploy/{{ release }}-api -c app -- /usr/local/bin/api seed
