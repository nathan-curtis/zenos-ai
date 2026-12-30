#!/bin/sh
# ZenOS OpenSearch writer (#101236). Called by shell_command.zen_opensearch_push.
#   opensearch_push.sh bulk    <https url> <base64 NDJSON>
#   opensearch_push.sh cleanup <https url> <install_id> <generation>
#   opensearch_push.sh count   <https url> <install_id>
#   opensearch_push.sh hashes  <https url> <base64 {"ids":[...]}>
# Prints the response body, then the HTTP status on its own last line. Status 000 means the
# request never got an answer. The write login is read from secrets.yaml here and handed to
# curl on stdin, so it is never an argument. The alias and the cleanup query are fixed here:
# a caller supplies no index name and no query.
set -u
alias_name="zenos-hyperindex-write"
secrets="${ZEN_SECRETS_FILE:-/config/secrets.yaml}"

fail() { echo "$1"; echo 000; exit 0; }

op="${1:-}"; url="${2:-}"
case "$url" in
  https://*) ;;
  http://127.0.0.1:*) [ "${ZEN_ALLOW_HTTP:-}" = "1" ] || fail https_required ;;
  *) fail https_required ;;
esac
url="${url%/}"

auth=$(sed -n 's/^opensearch_sync_authorization:[[:space:]]*//p' "$secrets" | head -n 1 | tr -d '\r' | sed 's/^"\(.*\)"[[:space:]]*$/\1/; s/^'"'"'\(.*\)'"'"'[[:space:]]*$/\1/')
[ -n "$auth" ] || fail no_write_login

body=$(mktemp) || fail no_temp_file
trap 'rm -f "$body"' EXIT

case "$op" in
  bulk)
    # HA trims a rendered template; _bulk needs the final newline, added here.
    { printf %s "${3:-}" | base64 -d; echo; } > "$body" || fail bad_body
    target="$url/_bulk?require_alias=true&refresh=wait_for&filter_path=errors,items.*.status,items.*.error.type,items.*.error.reason"
    type="application/x-ndjson"
    ;;
  cleanup)
    install="${3:-}"; generation="${4:-}"
    case "$install" in ""|*[!A-Za-z0-9_-]*) fail bad_install_id ;; esac
    case "$generation" in ""|*[!0-9]*) fail bad_generation ;; esac
    # Only what ZenOS itself wrote: other writers (the wiki) keep their records under the same
    # install and remove their own.
    printf '{"query":{"bool":{"filter":[{"term":{"install_id":"%s"}},{"term":{"source":"ha_registry"}},{"range":{"generation":{"lt":%s}}}]}}}' "$install" "$generation" > "$body"
    target="$url/$alias_name/_delete_by_query"
    # The test removes one record per batch, so its two-record teardown proves a removal that
    # spans batches (which needs the scroll permission) without writing a thousand records.
    [ "$install" = "zenos-sync-test" ] && target="$target?scroll_size=1"
    type="application/json"
    ;;
  count)
    install="${3:-}"
    case "$install" in ""|*[!A-Za-z0-9_-]*) fail bad_install_id ;; esac
    printf '{"query":{"term":{"install_id":"%s"}}}' "$install" > "$body"
    target="$url/$alias_name/_count"
    type="application/json"
    ;;
  hashes)
    # What the server already holds for these records, so unchanged ones are not sent again.
    printf %s "${3:-}" | base64 -d > "$body" || fail bad_body
    target="$url/$alias_name/_mget?_source_includes=content_hash&filter_path=docs._id,docs._source.content_hash"
    type="application/json"
    ;;
  *) fail unknown_operation ;;
esac

printf 'Authorization: %s\n' "$auth" |
  curl -sS --max-time 45 -H @- -H "Content-Type: $type" --data-binary @"$body" -w '\n%{http_code}' "$target"
exit 0
