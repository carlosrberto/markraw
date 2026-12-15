#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Checks a built website before it's published: the pages a deploy needs
# are there, every address the site gives for itself (canonical links,
# og:url, og:image, the sitemap, robots.txt) starts with the base URL, and
# no link points at a development server. Run by
# .github/workflows/website.yml after scripts/website.sh build.
#
# Usage: scripts/check-website-output.sh <folder> <base URL>
#        e.g. scripts/check-website-output.sh website/public https://markraw.carlosroberto.dev/

set -uo pipefail

dir=${1:?usage: scripts/check-website-output.sh <folder> <base URL>}
base=${2:?usage: scripts/check-website-output.sh <folder> <base URL>}
base=${base%/}/

failures=0
fail() { echo "error: $*" >&2; failures=$((failures + 1)); }

[ -d "$dir" ] || { echo "error: $dir isn't a folder" >&2; exit 1; }

for file in index.html 404.html sitemap.xml robots.txt docs/index.html download/index.html changelog/index.html gallery/index.html; do
    [ -s "$dir/$file" ] || fail "$file is missing or empty"
done

# The text files a visitor or a crawler reads; the vendored scripts and
# styles are left out.
pages=()
while IFS= read -r -d '' file; do
    pages+=("$file")
done < <(find "$dir" -type f \( -name '*.html' -o -name '*.xml' -o -name '*.txt' \) -print0)
[ "${#pages[@]}" -gt 0 ] || { echo "error: no pages in $dir" >&2; exit 1; }

# A development address left in a page: the build ran without SITE_URL.
if leftovers=$(grep -HnoE '(https?:)?//(localhost|127\.0\.0\.1|0\.0\.0\.0)[^"<> ]*' "${pages[@]}"); then
    fail "a development address is left in the site:"
    echo "$leftovers" | sed "s|^$dir/|  |" | sort -u | head -10 >&2
fi

# The site's own addresses. Hugo's minifier drops the quotes around some
# attribute values, so they're optional here.
own=$(
    grep -hoE '<link rel="?canonical"? href="?[^" >]+' "${pages[@]}" | sed -E 's/.*href="?//'
    grep -hoE '<meta property="?og:(url|image)"? content="?[^" >]+' "${pages[@]}" | sed -E 's/.*content="?//'
    grep -hoE '<loc>[^<]+' "$dir/sitemap.xml" | sed 's/<loc>//'
    grep -iE '^Sitemap:' "$dir/robots.txt" | sed -E 's/^[^:]+:[[:space:]]*//'
)
own=$(sort -u <<< "$own")
[ -n "$own" ] || fail "no canonical link, og:url or sitemap entry found"
foreign=''
while IFS= read -r url; do
    [ -z "$url" ] && continue
    case $url in
        "$base"*) ;;
        *) foreign+=$'\n'$url ;;
    esac
done <<< "$own"
foreign=$(grep -v '^$' <<< "$foreign" | sort -u)
if [ -n "$foreign" ]; then
    fail "$(wc -l <<< "$foreign" | tr -d ' ') of the site's own addresses don't start with $base:"
    head -10 <<< "$foreign" | sed 's/^/  /' >&2
fi

grep -qE "<link rel=\"?canonical\"? href=\"?${base}[\" >]" "$dir/index.html" ||
    fail "the home page's canonical link isn't $base"
grep -qiE "^Sitemap:[[:space:]]*${base}sitemap\.xml[[:space:]]*$" "$dir/robots.txt" ||
    fail "robots.txt doesn't name ${base}sitemap.xml"

if [ "$failures" -gt 0 ]; then
    echo "✗ Website output check failed: $failures problem(s) in $dir" >&2
    exit 1
fi
echo "✓ Website output check passed: ${#pages[@]} pages in $dir, base URL $base"
