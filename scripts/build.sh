#!/usr/bin/env bash
set -euo pipefail

export GOOS=linux GOARCH=amd64 CGO_ENABLED=0
mkdir -p dist
gofmt -d main.go
go build -buildvcs=false -trimpath -o dist/syspulse .
go version
go version -m dist/syspulse
readelf -h dist/syspulse | grep 'Advanced Micro Devices X86-64'
if readelf -l dist/syspulse | grep -q 'INTERP'; then
    echo "Unexpected dynamic ELF interpreter" >&2
    exit 1
fi
echo 'ELF linux/amd64: no dynamic interpreter'
dist/syspulse --version
