#!/bin/bash

REVISION_FILE=".version.build"

generate_build_ver() {
    if [[ -f "$REVISION_FILE" ]]; then
        REVISION=$(<"$REVISION_FILE")
    else
        REVISION="2501"
    fi

    ((REVISION++))

    echo "$REVISION" > "$REVISION_FILE"

    local year=$(date +"%y")
    local month=$(date +"%m")
    local day=$(date +"%d")
    local hour=$(date +"%H")
    local minute=$(date +"%M")

    # Tens of minutes, not hundredths of one: a minute is 00-59, so minute/100 was
    # always 0 and every build in an hour carried the same stamp. Two builds ten
    # minutes apart could not be told apart by their version.
    local minute_ten=$((10#$minute / 10))

    local build_ver="${year}${month#0}${day#0}${hour#0}${minute_ten}"

    echo "$build_ver.$REVISION"
}
