#!/bin/sh
# ZenOS Grocy product picture writer (#101279). Called by shell_command.zen_grocy_product_picture.
#   grocy_picture_push.sh <grocy url> <product id> <job id>
# Uploads /media/tmp/snapshot/print_<job id>.png and sets it as the product's picture. Prints
# one word: ok, or why not. The API key is read from secrets.yaml here and handed to curl on
# stdin, so it is never an argument and never printed. The file is named by the job id alone,
# so a caller cannot point this at another file.
set -u
secrets="${ZEN_SECRETS_FILE:-/config/secrets.yaml}"

fail() { echo "$1"; exit 0; }

url="${1:-}"; product="${2:-}"; job="${3:-}"
case "$url" in http://*|https://*) ;; *) fail no_grocy_url ;; esac
url="${url%/}"
case "$product" in ""|*[!0-9]*) fail bad_product_id ;; esac
case "$job" in ""|*[!a-f0-9]*) fail bad_job_id ;; esac

file="/media/tmp/snapshot/print_$job.png"
[ -s "$file" ] || fail no_picture_file

key=$(sed -n 's/^grocy_api_key:[[:space:]]*//p' "$secrets" | head -n 1 | tr -d '\r' | sed 's/^"\(.*\)"[[:space:]]*$/\1/; s/^'"'"'\(.*\)'"'"'[[:space:]]*$/\1/')
[ -n "$key" ] || fail no_api_key

name="print_$job.png"
encoded=$(printf %s "$name" | base64 | tr -d '\n')

code=$(printf 'GROCY-API-KEY: %s\n' "$key" | curl -sS -m 30 -o /dev/null -w '%{http_code}' -X PUT \
  -H @- -H 'Content-Type: application/octet-stream' --data-binary @"$file" \
  "$url/api/files/productpictures/$encoded" 2>/dev/null)
case "$code" in 2??) ;; *) fail "upload_failed_$code" ;; esac

code=$(printf 'GROCY-API-KEY: %s\n' "$key" | curl -sS -m 30 -o /dev/null -w '%{http_code}' -X PUT \
  -H @- -H 'Content-Type: application/json' --data "{\"picture_file_name\":\"$name\"}" \
  "$url/api/objects/products/$product" 2>/dev/null)
case "$code" in 2??) ;; *) fail "set_failed_$code" ;; esac

echo ok
