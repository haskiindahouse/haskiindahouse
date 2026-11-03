#!/bin/bash
# the wall and the hunt line. a workflow runs this script each day.
set -euo pipefail

# the wall: one badge for each PUBLIC project that has bug reports from me (not my own or work repos).
# keep is:public: a run with a user token must not show the names of private repos.
# a report does not count when i closed it, when the project closed it as not planned or as a duplicate,
# or when a label tells that it is not a bug.
# projects that are not on the wall (open-vsx.org: a request for a namespace, not a bug).
SKIP='^(http4s/http4s|AugustNagro/magnum|zio/zio-schema|EclipseFdn/open-vsx.org)$'
NOTBUG='^(ai-slop|invalid|wontfix|won.t fix|duplicate|not a bug|not-a-bug|question|spam|works as intended)$'
QUERY='query($endCursor: String) {
  search(type: ISSUE, first: 100, after: $endCursor, query: "author:haskiindahouse is:issue is:public") {
    pageInfo { hasNextPage endCursor }
    nodes { ... on Issue {
      repository { nameWithOwner primaryLanguage { name } }
      state stateReason labels(first: 20) { nodes { name } }
      timelineItems(itemTypes: [CLOSED_EVENT], last: 1) { nodes { ... on ClosedEvent { actor { login } } } }
    } }
  }
}'
ITEMS=$(gh api graphql --paginate -f query="$QUERY" | jq -r --arg notbug "$NOTBUG" '.data.search.nodes[]
  | select(.state == "OPEN" or ((.timelineItems.nodes[0].actor.login // "") != "haskiindahouse"))
  | select(.stateReason != "NOT_PLANNED" and .stateReason != "DUPLICATE")
  | select(any(.labels.nodes[].name; ascii_downcase | test($notbug)) | not)
  | "\(.repository.nameWithOwner) \(.repository.primaryLanguage.name // "-")"' \
  | grep -v -E '^(haskiindahouse|genproof|FitChoice)/' | awk -v skip="$SKIP" '!($1 ~ skip)' \
  | sort | uniq -c | sort -rn)

TOTAL_BUGS=0
NPROJ=0
WALL=""
while read -r count repo lang; do
  [ -z "$repo" ] && continue
  TOTAL_BUGS=$((TOTAL_BUGS + count))
  NPROJ=$((NPROJ + 1))
  case "$lang" in
    Scala) slug=scala ;; Python) slug=python ;; JavaScript) slug=javascript ;;
    TypeScript) slug=typescript ;; Go) slug=go ;; Java) slug=openjdk ;;
    Kotlin) slug=kotlin ;; Rust) slug=rust ;; C) slug=c ;; C++) slug=cplusplus ;;
    Haskell) slug=haskell ;; Ruby) slug=ruby ;; Groovy) slug=apachegroovy ;;
    Shell) slug=gnubash ;; HTML) slug=html5 ;; *) slug="" ;;
  esac
  name=$(basename "$repo" | tr '[:upper:]' '[:lower:]' | sed 's/-/--/g; s/_/__/g')
  url="https://github.com/$repo/issues?q=author%3Ahaskiindahouse"
  badge="https://img.shields.io/badge/${name}-${count}-555?style=flat-square&labelColor=24292e"
  if [ -n "$slug" ]; then badge="$badge&logo=$slug&logoColor=white"; fi
  WALL="$WALL<a href=\"$url\"><img src=\"$badge\" alt=\"$repo\"></a> "
done <<< "$ITEMS"

HUNT="$TOTAL_BUGS bug reports in $NPROJ open-source projects"
perl -0pi -e "s|<!--hunt-->.*?<!--/hunt-->|<!--hunt-->$HUNT<!--/hunt-->|s" README.md
perl -0pi -e "s|<!--wall-->.*?<!--/wall-->|<!--wall-->$WALL<!--/wall-->|s" README.md
echo "hunt: $HUNT"
