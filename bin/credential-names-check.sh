#!/bin/sh
# Flag credential-like file NAMES in the current git repo. Prints paths only,
# never file contents.
#
# Usage: credential-names-check.sh [warn|enforce|off]   (default: warn)
#   warn     print ::warning annotations, exit 0
#   enforce  print ::error annotations, exit 1 when anything matches
#   off      do nothing, exit 0
#
# Checked: tracked files (git ls-files) plus untracked, non-ignored files
# (git ls-files --others --exclude-standard) of the repo in the current
# directory. Nested git repos (for example cloned dependencies) are listed by
# git as a single "dir/" entry and are never descended into.

set -f

mode=${1:-${CREDENTIAL_CHECK:-warn}}

case $mode in
off)
  echo "credential-names-check: mode=off, skipping"
  exit 0
  ;;
warn | enforce) ;;
*)
  echo "::error::credential-names-check: unknown mode '$mode' (use warn, enforce or off)"
  exit 2
  ;;
esac

# Prints "<pattern>" for the first pattern that matches path $1, else nothing.
match_pattern() {
  p=$1
  base=${p##*/}
  case $base in
  credentials*) echo "credentials*" ;;
  *.tfrc.json) echo "*.tfrc.json" ;;
  auth.json) echo "auth.json" ;;
  oauth_creds.json) echo "oauth_creds.json" ;;
  id_*) echo "id_*" ;;
  *.pem) echo "*.pem" ;;
  .npmrc) echo ".npmrc" ;;
  *)
    case /$p in
    */cli/cache/*) echo "cli/cache/" ;;
    esac
    ;;
  esac
}

list=$(
  {
    git -c core.quotepath=off ls-files
    git -c core.quotepath=off ls-files --others --exclude-standard
  } | sort -u
) || {
  echo "::error::credential-names-check: not a git repository"
  exit 2
}

if [ "$mode" = "enforce" ]; then
  level=error
else
  level=warning
fi

count=0
# Split on newlines only so paths with spaces survive.
oldifs=$IFS
IFS='
'
for f in $list; do
  pat=$(match_pattern "$f")
  [ -n "$pat" ] || continue
  count=$((count + 1))
  echo "::$level file=$f::Credential-like file name (matches $pat). Remove it from the repo or add it to .gitignore."
done
IFS=$oldifs

if [ "$count" -eq 0 ]; then
  echo "credential-names-check: no credential-like file names found"
  exit 0
fi

echo "credential-names-check: $count credential-like file name(s) found (mode=$mode)"
if [ "$mode" = "enforce" ]; then
  exit 1
fi
exit 0
