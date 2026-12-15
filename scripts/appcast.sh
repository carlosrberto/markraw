#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Writes appcast.xml — the Sparkle update feed — for one release. It's uploaded
# as an asset of the GitHub Release, and the app's SUFeedURL points at
# releases/latest/download/appcast.xml, so publishing a release is what makes
# installed copies see the update.
#
#   scripts/appcast.sh <version> <build> <zip> <sign_update> > appcast.xml
#
# The zip is signed with the EdDSA private key in the login keychain (created
# once with `make sparkle-keys`); release notes come from the matching
# `## [<version>]` section of CHANGELOG.md.
set -euo pipefail

version="${1:?usage: appcast.sh <version> <build> <zip> <sign_update>}"
build="${2:?missing build number}"
zip="${3:?missing zip path}"
sign_update="${4:?missing path to the sign_update tool}"

repo="https://github.com/carlosrberto/markraw"
min_os=$(awk '/MACOSX_DEPLOYMENT_TARGET:/ { gsub(/"/, "", $2); print $2; exit }' project.yml)

# Refuse to sign with a keychain key that doesn't match the key baked into the
# app (SPARKLE_PUBLIC_ED_KEY): installed copies would reject the update.
project_key=$(awk '/SPARKLE_PUBLIC_ED_KEY:/ { gsub(/"/, "", $2); print $2; exit }' project.yml)
keychain_key=$("$(dirname "$sign_update")/generate_keys" -p 2>/dev/null || true)
if [ -z "$project_key" ] || [ "$keychain_key" != "$project_key" ]; then
    echo "The keychain's Sparkle key doesn't match SPARKLE_PUBLIC_ED_KEY in project.yml." >&2
    echo "  keychain: ${keychain_key:-<none>}" >&2
    echo "  project:  ${project_key:-<empty>}" >&2
    exit 1
fi

# sign_update prints: sparkle:edSignature="…" length="…"
signature=$("$sign_update" "$zip")
case "$signature" in
    *edSignature=*) ;;
    *) echo "sign_update failed: $signature" >&2; exit 1 ;;
esac

# The CHANGELOG section as minimal HTML (### headings, "- " bullets, **bold**,
# `code`) — Sparkle shows it in the update window.
notes=$(awk -v ver="$version" '
    $0 ~ "^## \\[" ver "\\]" { f = 1; next }
    /^## \[/ { f = 0 }
    f' CHANGELOG.md | awk '
    function inline(s) {
        gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s)
        while (match(s, /\*\*[^*]+\*\*/)) s = substr(s, 1, RSTART - 1) "<b>" substr(s, RSTART + 2, RLENGTH - 4) "</b>" substr(s, RSTART + RLENGTH)
        while (match(s, /`[^`]+`/)) s = substr(s, 1, RSTART - 1) "<code>" substr(s, RSTART + 1, RLENGTH - 2) "</code>" substr(s, RSTART + RLENGTH)
        return s
    }
    /^### / { if (ul) { print "</ul>"; ul = 0 } print "<h3>" inline(substr($0, 5)) "</h3>"; next }
    /^- /   { if (!ul) { print "<ul>"; ul = 1 } print "<li>" inline(substr($0, 3)) "</li>"; next }
    /^$/    { next }
            { if (ul) { print "</ul>"; ul = 0 } print "<p>" inline($0) "</p>" }
    END     { if (ul) print "</ul>" }')
[ -n "$notes" ] || notes="<p><a href=\"$repo/releases/tag/v$version\">Release notes</a></p>"

cat <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Markraw</title>
    <link>$repo</link>
    <item>
      <title>Version $version</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$build</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$min_os</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>$repo/releases/tag/v$version</sparkle:fullReleaseNotesLink>
      <description><![CDATA[
$notes
      ]]></description>
      <enclosure url="$repo/releases/download/v$version/$(basename "$zip")" type="application/octet-stream" $signature />
    </item>
  </channel>
</rss>
EOF
