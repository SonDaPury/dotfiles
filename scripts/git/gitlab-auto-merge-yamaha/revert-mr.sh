#!/usr/bin/env bash
set -Eeuo pipefail

readonly SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/utils.sh"
source "$SCRIPT_DIR/lib/config.sh"
source "$SCRIPT_DIR/lib/logger.sh"
source "$SCRIPT_DIR/lib/gitlab-api.sh"
source "$SCRIPT_DIR/lib/revert-plan.sh"

BRANCHES=(develop staging uat main)
SOURCE_COMMITS=()
PLAN=()
declare -A SOURCE_PATCH=() SOURCE_SUBJECT=()
SUMMARY=()
TEMP=''
WORKTREE=''
APPLY=false
FAILED=false

usage() {
  cat <<'HELP'
Usage: ./revert-mr.sh [--config PATH] --mr URL|IID [--apply|--dry-run]

Preview a revert of a merged develop MR on develop, staging, uat and main.
With --apply, open revert MRs for manual merge and label originals whose
revert MRs have already been merged. For an IID, --config is required.
A URL selects the Yamaha configuration using the local clone's origin.
HELP
}

project_key() {
  local url="${1%/}" host path
  if [[ "$url" =~ ^(https?|ssh)://([^/]+)/(.+)$ ]]; then
    host="${BASH_REMATCH[2]##*@}"
    path="${BASH_REMATCH[3]}"
  elif [[ "$url" =~ ^[^@/]+@([^:]+):(.+)$ ]]; then
    host="${BASH_REMATCH[1]}"
    path="${BASH_REMATCH[2]}"
  else
    return 1
  fi
  if [[ "$url" == ssh://* ]]; then
    host="${host%%:*}"
  fi
  printf '%s/%s\n' "${host,,}" "${path%.git}"
}

config_project_key() (
  source "$1"
  LOCAL_REPO_PATH="$(utils_resolve_path "$LOCAL_REPO_PATH" "$(dirname -- "$1")")"
  project_key "$(git -C "$LOCAL_REPO_PATH" config --get remote.origin.url)"
)

revert_select_config() {
  local expected="$1" config selected=''
  for config in "$SCRIPT_DIR"/config/yamaha_*.conf; do
    if [[ "$(config_project_key "$config" 2>/dev/null)" == "$expected" ]]; then
      [[ -z "$selected" ]] || utils_die 'Several Yamaha configs match this URL. Specify --config.'
      selected="$config"
    fi
  done
  [[ -n "$selected" ]] || utils_die 'No Yamaha configuration matches the MR URL and a local clone. Check origin or specify --config.'
  printf '%s\n' "$selected"
}

revert_verify_origin() {
  local project="$1" fetch_urls push_urls actual expected ssh
  fetch_urls="$(git config --get-all remote.origin.url)" || utils_die 'origin is missing'
  push_urls="$(git config --get-all remote.origin.pushurl || true)"
  expected="$(project_key "$(jq -er '.http_url_to_repo // .web_url' <<<"$project")")" || return 1
  ssh="$(project_key "$(jq -r '.ssh_url_to_repo // empty' <<<"$project")" || true)"
  for actual in "$fetch_urls" "${push_urls:-$fetch_urls}"; do
    [[ "$actual" != *$'\n'* ]] || utils_die 'origin must have a single fetch and push URL'
    actual="$(project_key "$actual")" || utils_die 'Could not identify the GitLab project from origin'
    [[ "$actual" == "$expected" || "$actual" == "$ssh" ]] || utils_die 'origin and the GitLab project do not match'
  done
}

revert_api_list() {
  local endpoint="$1" page=1 count items='[]'
  while :; do
    gitlab_api_request GET "$endpoint?page=$page&per_page=100" || return 1
    gitlab_api_expect_status 200 || return 1
    count="$(jq -e 'if type == "array" then length else error("Expected an array") end' <<<"$GITLAB_API_BODY")" || return 1
    items="$(jq -c --argjson page "$GITLAB_API_BODY" '. + $page' <<<"$items")" || return 1
    ((count == 100)) || break
    ((page += 1))
  done
  GITLAB_API_BODY="$items"
}

revert_remove_worktree() {
  if [[ -n "$WORKTREE" ]]; then
    git worktree remove --force "$WORKTREE" || return 1
    WORKTREE=''
  fi
}

revert_cleanup() {
  revert_remove_worktree || return 1
  [[ -z "$TEMP" ]] || rm -rf -- "$TEMP"
}

revert_result() {
  SUMMARY+=("$branch | $1 | ${2:--}")
}

revert_find_existing() {
  local source_encoded payload
  source_encoded="$(gitlab_api_url_encode "$source")" || return 1
  gitlab_api_request GET "/projects/$PROJECT_ID/merge_requests?source_branch=$source_encoded&target_branch=$branch&state=all&per_page=100" || return 1
  gitlab_api_expect_status 200 || return 1
  payload="$(jq -ce --argjson project "$PROJECT_ID" '[.[] |
    select(.source_project_id == $project and .target_project_id == $project)] |
    sort_by(.iid) | reverse' <<<"$GITLAB_API_BODY")" || return 1
  EXISTING="$(jq -c 'map(select(.state == "opened" or .state == "merged")) | .[0] // null' <<<"$payload")" || return 1
  if [[ "$EXISTING" == null ]]; then
    EXISTING="$(jq -c '.[0] // null' <<<"$payload")" || return 1
  fi
}

revert_sync_labels() {
  local description="$1" selected commit related mr_iid mr_commits merge squash candidates
  local -A reverted=() associated=() complete=()
  selected="$(sed -n 's/^Yamaha revert commits: //p' <<<"$description")" || return 1
  [[ "$selected" =~ ^[0-9a-f]{40}([[:blank:]][0-9a-f]{40})*$ ]] || return 1
  local -a commits
  read -ra commits <<<"$selected"
  for commit in "${commits[@]}"; do
    revert_is_ancestor "$commit" "$tip" || return 1
    reverted[$commit]=true
  done

  if [[ "$branch" == develop ]]; then
    complete[$IID]=true
  fi
  for commit in "${commits[@]}"; do
    revert_api_list "/projects/$PROJECT_ID/repository/commits/$commit/merge_requests" || return 1
    candidates="$(jq -r --arg target "$branch" --argjson project "$PROJECT_ID" \
      '.[] | select(.state == "merged" and .target_branch == $target and .target_project_id == $project) | .iid' \
      <<<"$GITLAB_API_BODY")" || return 1
    while IFS= read -r mr_iid; do
      [[ -z "$mr_iid" ]] || associated[$mr_iid]=true
    done <<<"$candidates"
  done

  for mr_iid in "${!associated[@]}"; do
    [[ -z "${complete[$mr_iid]:-}" ]] || continue
    gitlab_api_get_merge_request "$mr_iid" || return 1
    merge="$(jq -r '.merge_commit_sha // empty' <<<"$GITLAB_API_BODY")" || return 1
    squash="$(jq -r '.squash_commit_sha // empty' <<<"$GITLAB_API_BODY")" || return 1
    if [[ -n "${reverted[${merge:-none}]:-}${reverted[${squash:-none}]:-}" ]]; then
      complete[$mr_iid]=true
      continue
    fi
    revert_api_list "/projects/$PROJECT_ID/merge_requests/$mr_iid/commits" || return 1
    mr_commits="$(jq -r '.[].id' <<<"$GITLAB_API_BODY")" || return 1
    [[ -n "$mr_commits" ]] || continue
    related=true
    while IFS= read -r commit; do
      if [[ -z "${reverted[$commit]:-}" ]]; then
        related=false
        break
      fi
    done <<<"$mr_commits"
    if [[ "$related" == true ]]; then
      complete[$mr_iid]=true
    else
      printf '%s: MR !%s also contains commits outside this revert. Label skipped.\n' "$branch" "$mr_iid" >&2
    fi
  done

  for mr_iid in "${!complete[@]}"; do
    if [[ "$APPLY" == true ]]; then
      gitlab_api_add_merge_request_label "$mr_iid" Reverted || return 1
      printf '%s: label Reverted applied to !%s\n' "$branch" "$mr_iid"
    else
      printf '%s: would apply label Reverted to !%s\n' "$branch" "$mr_iid"
    fi
  done
}

revert_build_commit() {
  local commit
  local -a mainline
  WORKTREE="$TEMP/worktree"
  git worktree add --quiet --detach "$WORKTREE" "$tip" || { WORKTREE=''; return 1; }
  for commit in "${PLAN[@]}"; do
    mainline=()
    if git rev-parse --verify -q "$commit^2" >/dev/null; then
      [[ "$commit" == "$NATIVE_COMMIT" ]] || return 1
      mainline=(-m 1)
    fi
    if ! git -C "$WORKTREE" -c rerere.enabled=false revert --no-commit "${mainline[@]}" "$commit" >"$TEMP/revert-output" 2>&1; then
      printf '%s: could not revert %s\n' "$branch" "$commit" >&2
      cat "$TEMP/revert-output" >&2
      git -C "$WORKTREE" diff --name-only --diff-filter=U >&2
      return 2
    fi
  done
  TREE="$(git -C "$WORKTREE" write-tree)" || return 1
  local base_tree
  base_tree="$(git rev-parse "$tip^{tree}")" || return 1
  if [[ "$TREE" == "$base_tree" ]]; then
    return 3
  fi
}

revert_publish() {
  local remote_tip='' target_tip='' local_tip refs sha ref
  refs="$(git ls-remote --refs origin "refs/heads/$source" "refs/heads/$branch")" || return 1
  while IFS=$'\t' read -r sha ref; do
    case "$ref" in
      "refs/heads/$source") remote_tip="$sha" ;;
      "refs/heads/$branch") target_tip="$sha" ;;
    esac
  done <<<"$refs"
  if [[ "$target_tip" != "$tip" ]]; then
    printf '%s: target branch changed during preparation. Run again.\n' "$branch" >&2
    return 1
  fi
  if [[ -n "$remote_tip" ]]; then
    # Resume a previous successful push only when the remote commit is exactly this plan.
    git cat-file -e "$remote_tip^{commit}" 2>/dev/null || return 1
    if [[ "$(git show -s --format='%P %T' "$remote_tip")" != "$tip $TREE" ||
          "$(git show -s --format=%B "$remote_tip")" != "$message" ]]; then
      printf '%s: remote branch %s already exists with a different base or patch.\n' "$branch" "$source" >&2
      return 1
    fi
  else
    local_tip="$(printf '%s\n' "$message" | git -C "$WORKTREE" commit-tree "$TREE" -p "$tip")" || return 1
    # An empty lease disallows overwriting even if another process creates the ref first.
    git push --force-with-lease="refs/heads/$source:" origin "$local_tip:refs/heads/$source" || return 1
  fi

  if ! DELETE_SOURCE_BRANCH=true gitlab_api_create_merge_request "$source" "$branch" "$title" "$description"; then
    revert_find_existing || return 1
    [[ "$EXISTING" != null ]] || return 1
    GITLAB_API_BODY="$EXISTING"
  fi
  jq -er --arg marker "$marker" --arg source "$source" --arg branch "$branch" \
    'select(.source_branch == $source and .target_branch == $branch and
      (.state == "opened" or .state == "merged") and
      ((.description // "" | split("\n") | index($marker)) != null)) | .web_url' \
    <<<"$GITLAB_API_BODY"
}

revert_process_branch() {
  local branch="$1" tip source marker description message title state url status
  source="revert/mr-$IID/$branch"
  marker="<!-- yamaha-revert:$PROJECT_ID:$IID:$branch -->"
  if ! tip="$(git rev-parse --verify -q "refs/remotes/origin/$branch^{commit}")"; then
    revert_result 'Remote branch missing'
    return 1
  fi
  if ! revert_find_existing; then
    revert_result 'Could not check existing revert MRs'
    return 1
  fi
  if [[ "$EXISTING" != null ]]; then
    state="$(jq -r '.state' <<<"$EXISTING")"
    url="$(jq -r '.web_url' <<<"$EXISTING")"
    description="$(jq -r '.description // ""' <<<"$EXISTING")"
    if ! grep -Fxq -- "$marker" <<<"$description"; then
      revert_result 'Source branch is used by another MR' "$url"
      return 1
    fi
    case "$state" in
      opened) revert_result 'Already open, merge manually' "$url"; return 0 ;;
      merged)
        if revert_sync_labels "$description"; then
          revert_result 'Revert merged' "$url"
          return 0
        fi
        revert_result 'Revert merged, label update needs review' "$url"
        return 1
        ;;
      *) revert_result 'Existing revert MR was closed' "$url"; return 1 ;;
    esac
  fi

  status=0
  revert_plan_branch "$tip" || status=$?
  case "$status" in
    0) ;;
    2) revert_result "Needs review. $PLAN_NOTE"; return 1 ;;
    *) revert_result 'Could not inspect branch history'; return 1 ;;
  esac
  if (("${#PLAN[@]}" == 0)); then
    revert_result "$PLAN_NOTE"
    return 0
  fi

  printf '%s: commits to revert %s\n' "$branch" "${PLAN[*]}"
  status=0
  revert_build_commit || status=$?
  case "$status" in
    0) ;;
    2) revert_result 'Revert conflict or Git error'; return 1 ;;
    3) revert_result 'Revert would leave the tree unchanged'; return 0 ;;
    *) revert_result 'Could not prepare revert'; return 1 ;;
  esac
  if [[ "$APPLY" != true ]]; then
    revert_result 'Would create MR' "$source"
    return 0
  fi

  title="Revert !$IID on $branch"
  description="$(printf '%s\n\n' "$marker"; printf 'Reverts changes from %s.\n\nYamaha revert commits: %s' "$MR_URL" "${PLAN[*]}")"
  message="$(printf '%s\n\n%s' "$title" "$description")"
  if ! url="$(revert_publish)"; then
    revert_result "Publish failed. Retry with source $source"
    return 1
  fi
  revert_result 'Created, merge manually' "$url"
}

main() {
  local config='' input='' input_url='' input_key='' project mr commit_list commit branch dependency
  while (($#)); do
    case "$1" in
      --config|--mr)
        (($# >= 2)) || utils_die "Missing value for $1"
        if [[ "$1" == --config ]]; then config="$2"; else input="$2"; fi
        shift 2 ;;
      --apply) APPLY=true; shift ;;
      --dry-run) APPLY=false; shift ;;
      -h|--help) usage; return 0 ;;
      *) utils_die "Unknown argument: $1" ;;
    esac
  done
  if [[ "$input" =~ ^!?([1-9][0-9]*)$ ]]; then
    IID="${BASH_REMATCH[1]}"
    [[ -n "$config" ]] || utils_die '--config is required with an MR IID'
  elif [[ "$input" =~ ^(https?://[^[:space:]?#]+)/-/merge_requests/([1-9][0-9]*)/?([?#][^[:space:]]*)?$ ]]; then
    input_url="${BASH_REMATCH[1]}/-/merge_requests/${BASH_REMATCH[2]}"
    IID="${BASH_REMATCH[2]}"
    input_key="$(project_key "${input_url%/-/merge_requests/*}")" || return 1
    if [[ -z "$config" ]]; then
      config="$(revert_select_config "$input_key")" || return 1
    fi
  else
    utils_die 'Supply a GitLab MR URL or numeric IID with --mr'
  fi

  config_load "$config"
  for dependency in git curl jq; do utils_require_command "$dependency"; done
  [[ "$PROJECT_ID" =~ ^[1-9][0-9]*$ ]] || utils_die 'PROJECT_ID must be a positive integer'
  [[ "$GITLAB_URL" =~ ^https?:// ]] || utils_die 'GITLAB_URL must start with http:// or https://'
  LOCAL_REPO_PATH="$(utils_resolve_path "$LOCAL_REPO_PATH" "$CONFIG_DIR")"
  cd -- "$LOCAL_REPO_PATH" || return 1
  [[ "$(git rev-parse --is-shallow-repository)" == false ]] || utils_die 'A complete Git clone is required'
  TEMP="$(mktemp -d)" || return 1
  trap revert_cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  LOGGER_FILE="$TEMP/api.log"

  gitlab_api_get_project || return 1
  project="$GITLAB_API_BODY"
  revert_verify_origin "$project" || return 1
  gitlab_api_get_merge_request "$IID" || return 1
  mr="$GITLAB_API_BODY"
  if ! jq -e --argjson project "$PROJECT_ID" \
    '.state == "merged" and .target_branch == "develop" and .target_project_id == $project' <<<"$mr" >/dev/null; then
    utils_die "MR !$IID must be merged into develop in the configured project"
  fi
  MR_URL="$(jq -er '.web_url' <<<"$mr")" || return 1
  [[ -z "$input_url" || "$input_url" == "$MR_URL" ]] || utils_die 'The MR URL and configured project do not match'

  revert_api_list "/projects/$PROJECT_ID/merge_requests/$IID/commits" || return 1
  commit_list="$GITLAB_API_BODY"
  git fetch --prune --no-tags origin '+refs/heads/*:refs/remotes/origin/*' || return 1
  while IFS= read -r commit; do
    if ! git cat-file -e "$commit^{commit}" 2>/dev/null; then
      git fetch --no-tags origin "refs/merge-requests/$IID/head" ||
        utils_die 'The original MR commit history is unavailable in this clone'
      break
    fi
  done <<<"$(jq -r '.[].id' <<<"$commit_list")"
  revert_load_source "$mr" "$commit_list" refs/remotes/origin/develop ||
    utils_die "Could not verify the commits merged into develop for !$IID"

  if [[ "$APPLY" == true ]]; then
    printf 'Apply for %s\n' "$MR_URL"
  else
    printf 'Dry run for %s\n' "$MR_URL"
  fi
  for branch in "${BRANCHES[@]}"; do
    revert_process_branch "$branch" || FAILED=true
    revert_remove_worktree || utils_die "Could not remove temporary worktree $WORKTREE"
  done
  printf '\n'
  printf '%s\n' 'Branch | Result | MR or source branch' "${SUMMARY[@]}"
  [[ "$FAILED" == false ]] || return 2
}

main "$@"
