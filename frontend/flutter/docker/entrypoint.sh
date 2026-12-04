#!/bin/sh
set -eu

: "${API_BASE_URL:=http://127.0.0.1:8000}"

API_BASE_URL_JSON=$(jq -Rn --arg url "$API_BASE_URL" '$url')
export API_BASE_URL_JSON

config_file=/var/lib/nginx/html/config.js
temporary_file="${config_file}.tmp"

awk '
  {
    marker = "__API_BASE_URL_JSON__"
    position = index($0, marker)

    if (position) {
      printf "%s%s%s\n",
        substr($0, 1, position - 1),
        ENVIRON["API_BASE_URL_JSON"],
        substr($0, position + length(marker))
      replacements++
    } else {
      print
    }
  }
  END {
    if (replacements != 1) {
      print "expected exactly one API URL placeholder in config template" > "/dev/stderr"
      exit 1
    }
  }
' /etc/eduway/config.js.template > "$temporary_file"

mv "$temporary_file" "$config_file"
exec nginx -g 'daemon off;'
