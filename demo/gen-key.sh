#!/bin/sh
set -e
env_file="$(dirname "$0")/.env"
grep -q '^APIKEYS_MASTER_KEY=' "$env_file" 2>/dev/null || echo "APIKEYS_MASTER_KEY=$(openssl rand -base64 32)" >> "$env_file"
