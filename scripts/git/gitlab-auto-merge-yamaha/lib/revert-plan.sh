#!/usr/bin/env bash

revert_is_ancestor() {
  git merge-base --is-ancestor "$1" "$2"
}

REVERT_DIFF_OPTIONS=(--no-color --binary --no-renames --no-ext-diff --no-textconv --diff-algorithm=myers)

revert_diff_id() {
  git diff "${REVERT_DIFF_OPTIONS[@]}" "$1" "$2" | git patch-id --verbatim | cut -d' ' -f1
}

# Prefer the actual delta applied on develop, including merge conflict resolutions.
revert_load_source() {
  local mr="$1" commit_list="$2" develop="$3" merge squash head second parent commit landed
  local -A remaining=()
  merge="$(jq -r '.merge_commit_sha // empty' <<<"$mr")" || return 1
  squash="$(jq -r '.squash_commit_sha // empty' <<<"$mr")" || return 1
  head="$(jq -er '.diff_refs.head_sha // .sha' <<<"$mr")" || return 1
  DIFF_BASE="$(jq -er '.diff_refs.base_sha' <<<"$mr")" || return 1
  git cat-file -e "$DIFF_BASE^{commit}" || return 1

  NATIVE_COMMIT=''
  if [[ -n "$merge" ]] && git rev-parse --verify -q "$merge^2" >/dev/null; then
    second="$(git rev-parse "$merge^2")" || return 1
    revert_is_ancestor "${squash:-$head}" "$second" || return 1
    NATIVE_COMMIT="$merge"
  elif [[ -n "$squash" ]]; then
    NATIVE_COMMIT="$squash"
  fi

  parent=''
  if [[ -n "$NATIVE_COMMIT" ]]; then
    revert_is_ancestor "$NATIVE_COMMIT" "$develop" || return 1
    parent="$(git rev-parse "$NATIVE_COMMIT^1")" || return 1
    SOURCE_COMMITS+=("$NATIVE_COMMIT")
    # The squash SHA can be the commit used by cherry-pick -x.
    [[ -z "$squash" || "$squash" == "$NATIVE_COMMIT" ]] || SOURCE_COMMITS+=("$squash")
  else
    revert_is_ancestor "${merge:-$head}" "$develop" || return 1
  fi

  while IFS= read -r commit; do
    [[ -n "$commit" && "$commit" != "$NATIVE_COMMIT" && "$commit" != "$squash" ]] || continue
    # A side merge in the feature branch is not an atomic feature commit.
    [[ -z "$parent" ]] || ! revert_is_ancestor "$commit" "$parent" || continue
    if git rev-parse --verify -q "$commit^2" >/dev/null; then
      [[ -n "$NATIVE_COMMIT" ]] || return 1
      continue
    fi
    git rev-parse --verify -q "$commit^1" >/dev/null || return 1
    SOURCE_COMMITS+=("$commit")
    remaining[$commit]=true
  done <<<"$(jq -r '.[].id' <<<"$commit_list")"
  (("${#SOURCE_COMMITS[@]}" > 0)) || return 1

  AGGREGATE_PATCH=''
  if [[ -n "$NATIVE_COMMIT" ]]; then
    AGGREGATE_PATCH="$(revert_diff_id "$NATIVE_COMMIT^1" "$NATIVE_COMMIT")" || return 1
  else
    # A linear fast-forward can also be promoted later as one squash commit.
    landed="${merge:-$head}"
    parent="$landed"
    while [[ -n "${remaining[$parent]:-}" ]]; do
      unset 'remaining[$parent]'
      parent="$(git rev-parse "$parent^1")" || return 1
    done
    if ((${#remaining[@]} == 0)); then
      AGGREGATE_PATCH="$(revert_diff_id "$parent" "$landed")" || return 1
    fi
  fi
  for commit in "${SOURCE_COMMITS[@]}"; do
    SOURCE_PATCH[$commit]="$(revert_diff_id "$commit^1" "$commit")" || return 1
    SOURCE_SUBJECT[$commit]="$(git show -s --format=%s "$commit")" || return 1
  done
}

# A trailer or a matching reverse patch is evidence of a historical undo.
# An undo that was itself undone needs review unless a new plan can be verified.
revert_find_undo() {
  local candidate="$1" undo patch
  local -a undos=()
  patch="$(revert_diff_id "$candidate" "$candidate^1")" || return 2
  for undo in "${history[@]}"; do
    [[ "$undo" != "$candidate" ]] || break
    if [[ "${messages[$undo]}" == *"This reverts commit $candidate."* ||
          "${messages[$undo]}" == *"This reverts commit $candidate,"* ||
          ( -n "$patch" && "${patches[$undo]:-}" == "$patch" ) ]]; then
      if revert_is_ancestor "$candidate" "$undo"; then
        undos+=("$undo")
      fi
    fi
  done
  (("${#undos[@]}" <= 1)) || return 2
  (("${#undos[@]}" == 1)) || return 1
  for undo in "${history[@]}"; do
    [[ "$undo" != "${undos[0]}" ]] || break
    if [[ "${messages[$undo]}" == *"This reverts commit ${undos[0]}."* ||
          "${messages[$undo]}" == *"This reverts commit ${undos[0]},"* ]]; then
      return 2
    fi
  done
  return 0
}

revert_plan_branch() {
  local tip="$1" commit subject body patch original candidate undo_status key
  local native='' aggregate='' historical_undo=false
  local -a history=() candidates=()
  local -A patches=() messages=() matches=() active=() suspect=()
  PLAN=()
  PLAN_NOTE=''

  # Write the pipelines to files so a Git failure cannot be mistaken for zero matches.
  git log --topo-order -z --format='%H%x00%s%x00%b' "$tip" "^$DIFF_BASE" >"$TEMP/history" || return 1
  git log --no-merges -p "${REVERT_DIFF_OPTIONS[@]}" \
    --pretty=medium "$tip" "^$DIFF_BASE" | git patch-id --verbatim >"$TEMP/patches" || return 1
  while read -r patch commit; do
    patches[$commit]="$patch"
  done <"$TEMP/patches"

  while IFS= read -r -d '' commit && IFS= read -r -d '' subject && IFS= read -r -d '' body; do
    history+=("$commit")
    messages[$commit]="$body"
    patch="${patches[$commit]:-}"
    if [[ -n "$NATIVE_COMMIT" && "$commit" == "$NATIVE_COMMIT" ]]; then
      native="$commit"
      continue
    fi
    if [[ -n "$patch" && "$patch" == "$AGGREGATE_PATCH" ]]; then
      matches[$commit]=aggregate
      continue
    fi
    for original in "${SOURCE_COMMITS[@]}"; do
      if [[ "$commit" == "$original" ||
            ( -n "$patch" && "$patch" == "${SOURCE_PATCH[$original]}" ) ]]; then
        if [[ -n "${matches[$commit]:-}" && "${matches[$commit]}" != "$original" ]]; then
          PLAN_NOTE="Patch matches multiple commits in the original MR ($commit)"
          return 2
        fi
        matches[$commit]="$original"
      elif [[ "$body" == *"(cherry picked from commit $original)"* ||
              ( -n "${SOURCE_SUBJECT[$original]}" && "$subject" == "${SOURCE_SUBJECT[$original]}" ) ]]; then
        suspect[$commit]="$original"
      fi
    done
  done <"$TEMP/history"

  for commit in "${history[@]}"; do
    if [[ -n "$native" && "$commit" != "$native" ]] && revert_is_ancestor "$commit" "$native"; then
      continue
    fi
    key="${matches[$commit]:-}"
    [[ "$commit" != "$native" ]] || key=aggregate
    if [[ -n "$key" ]]; then
      undo_status=0
      revert_find_undo "$commit" || undo_status=$?
      case "$undo_status" in
        0) historical_undo=true; continue ;;
        1) ;;
        *) PLAN_NOTE="Ambiguous revert history for $commit"; return 2 ;;
      esac
      candidates+=("$commit")
      active[$key]="${active[$key]:-} $commit"
      [[ "$key" != aggregate ]] || aggregate="$commit"
    elif [[ -n "${suspect[$commit]:-}" ]]; then
      PLAN_NOTE="Possible cherry-pick with a different patch ($commit)"
      return 2
    fi
  done

  for key in "${!active[@]}"; do
    candidate="${active[$key]# }"
    if [[ "$candidate" == *' '* ]]; then
      PLAN_NOTE="Multiple active commits match the same change ($candidate)"
      return 2
    fi
  done
  if [[ -n "$aggregate" && "${#candidates[@]}" -gt 1 ]]; then
    PLAN_NOTE="Combined patch overlaps separately applied commits ($aggregate)"
    return 2
  fi
  PLAN=("${candidates[@]}")
  if (("${#PLAN[@]}" == 0)); then
    PLAN_NOTE='No matching commit found'
    [[ "$historical_undo" != true ]] || PLAN_NOTE='Already reverted in branch history'
  fi
}
