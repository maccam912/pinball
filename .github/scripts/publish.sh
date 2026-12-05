#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

# Publish jobs are serialized. Compare against prior public builds before
# creating a draft, since GitHub's release list can lag behind a publication.
highest=$(gh api --paginate --slurp 'repos/{owner}/{repo}/releases?per_page=100' |
    jq -r '[.[][] | select(.draft == false and .prerelease == false)
        | select(.tag_name | test("^build-[0-9a-f]{40}$"))
        | .name | capture("^Midnight Dispatch v0[.]1[.](?<code>[0-9]+)$").code | tonumber]
        | max // 0')

assets=(
    MidnightDispatch-Android.apk
    MidnightDispatch-Linux-x64.tar.gz
    MidnightDispatch-Windows-x64.zip
    MidnightDispatch-macOS.zip
)
for directory in releases/*; do
    name=${directory##*/}
    code=${name%%-*}
    commit=${name#*-}
    [[ "$code" =~ ^[1-9][0-9]*$ && "$commit" =~ ^[0-9a-f]{40}$ ]]
    tag="build-$commit"
    title="Midnight Dispatch v0.1.$code"
    notes="Build of commit $commit for Android (ARM), Linux and Windows (x86-64), and macOS (Universal)."

    # A retry can complete an interrupted draft. Leave published builds intact.
    if draft=$(gh release view "$tag" --json isDraft --jq .isDraft); then
        [[ "$draft" == true ]] || continue
    else
        gh release create "$tag" --target "$commit" --draft --title "$title" --notes "$notes"
    fi

    (
        cd "$directory"
        sha256sum --strict --check SHA256SUMS.txt
        gh release upload "$tag" "${assets[@]}" SHA256SUMS.txt --clobber
    )
    promote=false
    if (( code > highest )); then
        promote=true
        highest=$code
    fi
    gh release edit "$tag" --title "$title" --notes "$notes" --draft=false --latest="$promote"
done
