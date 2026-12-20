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
    access_key_id="{{ env('GARAGE_ACCESS_KEY_ID') }}"
    secret_access_key="{{ env('GARAGE_SECRET_ACCESS_KEY') }}"
    bucket="{{ env('GARAGE_BUCKET') }}"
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

    if ! "${garage[@]}" bucket info "${bucket}" >/dev/null 2>&1; then
        "${garage[@]}" bucket create "${bucket}"
    fi

    "${garage[@]}" bucket allow --read --write --key "${access_key_id}" "${bucket}"

test: test-backend test-app

[working-directory: 'backend']
test-backend pkgs="./...":
    go test -short {{ pkgs }}

[working-directory: 'app']
test-app:
    fvm flutter test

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

[working-directory: 'app/packages/cgg_api']
generate-api-dart:
    fvm dart pub get
    fvm dart run swagger_parser
    fvm dart run build_runner build

[working-directory: 'backend']
migrate: check-env
    #!/usr/bin/env bash
    set -euo pipefail
    host="{{ env('POSTGRES_HOST') }}"
    port="{{ env('POSTGRES_PORT') }}"
    user="{{ env('POSTGRES_USER') }}"
    password="{{ env('POSTGRES_PASSWORD') }}"
    dbname="{{ env('POSTGRES_DB') }}"
    dsn="host=${host} port=${port} user=${user} password=${password} dbname=${dbname} sslmode=disable"
    go tool goose -dir migrations postgres "${dsn}" up

[working-directory: 'backend']
migrate-down: check-env
    #!/usr/bin/env bash
    set -euo pipefail
    host="{{ env('POSTGRES_HOST') }}"
    port="{{ env('POSTGRES_PORT') }}"
    user="{{ env('POSTGRES_USER') }}"
    password="{{ env('POSTGRES_PASSWORD') }}"
    dbname="{{ env('POSTGRES_DB') }}"
    dsn="host=${host} port=${port} user=${user} password=${password} dbname=${dbname} sslmode=disable"
    go tool goose -dir migrations postgres "${dsn}" down-to 0

[working-directory: 'backend']
migrate-status: check-env
    #!/usr/bin/env bash
    set -euo pipefail
    host="{{ env('POSTGRES_HOST') }}"
    port="{{ env('POSTGRES_PORT') }}"
    user="{{ env('POSTGRES_USER') }}"
    password="{{ env('POSTGRES_PASSWORD') }}"
    dbname="{{ env('POSTGRES_DB') }}"
    dsn="host=${host} port=${port} user=${user} password=${password} dbname=${dbname} sslmode=disable"
    go tool goose -dir migrations postgres "${dsn}" status
