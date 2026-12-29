#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../native/portal"
base=../../../builds/v037
go build -trimpath -ldflags="-s -w" -o "$base/windows/portal-linux" .
GOOS=windows GOARCH=amd64 go build -trimpath -ldflags="-s -w -H windowsgui" -o "$base/windows/serveur-web.exe" .
cp "$(go env GOROOT)/LICENSE" "$base/windows/Licences/Go.txt"
