#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
test_dir="$(mktemp -d)"
trap 'rm -rf -- "$test_dir"' EXIT

export GIT_CONFIG_GLOBAL="$test_dir/gitconfig"
export GIT_CONFIG_NOSYSTEM=1
export GITLAB_TOKEN=test
export TEST_API="$test_dir/api.json"
export TEST_URL='https://gitlab.example.test/group/yamaha'
export PATH="$test_dir/bin:$PATH"
mkdir -p "$test_dir/bin" "$test_dir/tool/config"
cp "$script_dir/Makefile" "$script_dir/revert-mr.sh" "$test_dir/tool/"
ln -s "$script_dir/lib" "$test_dir/tool/lib"
git config --global user.name 'Test User'
git config --global user.email 'test@example.test'
git config --global init.defaultBranch main

cat >"$test_dir/bin/curl" <<'MOCK'
#!/usr/bin/env python3
import json
import os
import sys
from urllib.parse import urlparse, parse_qs

args = sys.argv[1:]
method = args[args.index("--request") + 1]
url = urlparse(args[-1])
query = parse_qs(url.query)
payload = json.loads(args[args.index("--data") + 1]) if "--data" in args else {}
path = url.path.removeprefix("/api/v4/projects/42")
state_file = os.environ["TEST_API"]
web = os.environ["TEST_URL"]
with open(state_file) as stream:
    data = json.load(stream)
code = 200
if path == "" and method == "GET":
    body = {"web_url": web, "http_url_to_repo": f"{web}.git"}
elif path == "/merge_requests" and method == "GET":
    body = [
        mr for mr in data["published"]
        if mr["source_branch"] == query["source_branch"][0]
        and mr["target_branch"] == query["target_branch"][0]
    ]
elif path == "/merge_requests" and method == "POST":
    assert payload["remove_source_branch"] is True
    assert {"auto_merge", "merge_when_pipeline_succeeds"}.isdisjoint(payload)
    if payload["target_branch"] in data.get("fail_once", []):
        data["fail_once"].remove(payload["target_branch"])
        body, code = {"message": "temporarily unavailable"}, 503
    else:
        iid = 100 + len(data["published"])
        body, code = {
            **payload, "iid": iid, "state": "opened",
            "source_project_id": 42, "target_project_id": 42,
            "web_url": f"{web}/-/merge_requests/{iid}",
        }, 201
        data["published"].append(body)
elif path.startswith("/repository/commits/") and method == "GET":
    sha = path.split("/")[3]
    body = [data["mrs"][str(iid)] for iid in data.get("associated", {}).get(sha, [])]
elif path.startswith("/merge_requests/"):
    iid = path.split("/")[2]
    if method == "GET":
        body = data["commits"][iid] if path.endswith("/commits") else data["mrs"][iid]
    elif method == "PUT":
        assert path == f"/merge_requests/{iid}"
        assert payload == {"add_labels": "Reverted"}
        data["labels"].append(iid)
        body = {}
    else:
        raise AssertionError((method, path))
else:
    raise AssertionError((method, path))
with open(state_file, "w") as stream:
    json.dump(data, stream)
print(json.dumps(body))
print(code, end="")
MOCK
chmod +x "$test_dir/bin/curl"

git init -q --bare "$test_dir/remote.git"
git init -q "$test_dir/clone"
git config --global "url.$test_dir/remote.git.insteadOf" "$TEST_URL.git"
cd "$test_dir/clone"
git remote add origin "$TEST_URL.git"
printf 'before\n' > shared
git add shared
git commit -qm base
base="$(git rev-parse HEAD)"

git switch -qc feature
printf 'feature\n' > shared
git commit -qam 'Edit shared file'
first="$(git rev-parse HEAD)"
printf 'new file\n' > added
git add added
git commit -qm 'Add feature file'
second="$(git rev-parse HEAD)"

git switch -qc develop "$base"
git merge -q --no-ff -m 'Merge feature' feature
merge="$(git rev-parse HEAD)"
git switch -qc staging "$base"
git commit --allow-empty -qm staging-base
git cherry-pick -x "$first" "$second" >/dev/null
staging_first="$(git rev-parse HEAD^)"
staging_second="$(git rev-parse HEAD)"
[[ "$staging_first" != "$first" && "$staging_second" != "$second" ]]
git switch -qc uat "$base"
git commit --allow-empty -qm uat-base
git cherry-pick "$second" >/dev/null
uat_pick="$(git rev-parse HEAD)"
[[ "$uat_pick" != "$second" ]]
git switch -q main
git cherry-pick "$first" >/dev/null
printf 'later edit\n' > shared
git commit -qam 'Change shared file after release'
git push -q origin develop staging uat main
printf 'dirty local file\n' > shared
printf 'untracked\n' > local-only

config="$test_dir/tool/config/yamaha_test.conf"
cat >"$config" <<EOF_CONFIG
LOCAL_REPO_PATH="$test_dir/clone"
GITLAB_URL="https://gitlab.example.test"
PROJECT_ID=42
EOF_CONFIG

url="$TEST_URL/-/merge_requests/1"
jq -n --arg url "$url" --arg base "$base" --arg first "$first" --arg second "$second" \
  --arg merge "$merge" --arg staging_first "$staging_first" --arg staging_second "$staging_second" '
  {mrs: {
    "1": {state:"merged", iid:1, target_branch:"develop", target_project_id:42,
          web_url:$url, merge_commit_sha:$merge, diff_refs:{head_sha:$second,base_sha:$base}},
    "2": {state:"merged", iid:2, target_branch:"staging", target_project_id:42},
    "3": {state:"merged", iid:3, target_branch:"staging", target_project_id:42}},
   commits: {"1":[{id:$first},{id:$second}],
             "2":[{id:$staging_first},{id:$staging_second}],
             "3":[{id:$staging_first},{id:$base}]},
   associated: {($staging_first):[2,3], ($staging_second):[2]},
   fail_once: ["uat"], published:[], labels:[]}' >"$TEST_API"

run_expect() {
  local expected="$1" status=0
  shift
  "$@" >"$test_dir/output" 2>&1 || status=$?
  if [[ "$status" != "$expected" ]]; then
    cat "$test_dir/output"
    printf 'Expected exit %s, got %s\n' "$expected" "$status" >&2
    exit 1
  fi
}

output_has() {
  if ! grep -F -- "$1" "$test_dir/output" >/dev/null; then
    cat "$test_dir/output"
    printf 'Missing output: %s\n' "$1" >&2
    exit 1
  fi
}

assert_clean_up() {
  [[ "$(git worktree list --porcelain | grep -c '^worktree ')" == 1 ]]
  [[ -z "$(git for-each-ref refs/heads/revert/)" ]]
}

run_expect 2 "$test_dir/tool/revert-mr.sh" --config "$config" --mr '!1'
output_has 'Dry run'
output_has "staging: commits to revert $staging_second $staging_first"
output_has "uat: commits to revert $uat_pick"
output_has 'main | Revert conflict'
jq -e '.published == [] and .labels == []' "$TEST_API" >/dev/null
[[ -z "$(git ls-remote origin 'refs/heads/revert/*')" ]]
assert_clean_up

# Make accepts the URL interactively and runs apply, including when a branch fails.
printf '%s\n' "$url" >"$test_dir/input"
run_expect 2 make -s -C "$test_dir/tool" revert-mr <"$test_dir/input"
output_has 'Apply for'
output_has 'develop | Created, merge manually'
output_has 'staging | Created, merge manually'
output_has 'uat | Publish failed'
output_has 'main | Revert conflict'
jq -e '([.published[].target_branch] | sort) == ["develop","staging"] and .labels == []' "$TEST_API" >/dev/null
uat_revert="$(git ls-remote origin refs/heads/revert/mr-1/uat | cut -f1)"
[[ -n "$uat_revert" ]]
assert_clean_up

run_expect 2 make -s -C "$test_dir/tool" revert-mr "MR_URL=$url"
output_has 'develop | Already open'
output_has 'staging | Already open'
output_has 'uat | Created, merge manually'
[[ "$(git ls-remote origin refs/heads/revert/mr-1/uat | cut -f1)" == "$uat_revert" ]]
jq -e '.published | length == 3' "$TEST_API" >/dev/null
git fetch -q origin
[[ "$(git show origin/revert/mr-1/uat:shared)" == before ]]
[[ -z "$(git ls-tree origin/revert/mr-1/uat added)" ]]
[[ "$(git rev-parse "$base^{tree}")" == "$(git rev-parse 'origin/revert/mr-1/staging^{tree}')" ]]
[[ "$(git rev-parse "$base^{tree}")" == "$(git rev-parse 'origin/revert/mr-1/develop^{tree}')" ]]
[[ "$(git branch --show-current)" == main && "$(cat shared)" == 'dirty local file' && -f local-only ]]
assert_clean_up

git push -q origin 'origin/revert/mr-1/develop:refs/heads/develop' 'origin/revert/mr-1/staging:refs/heads/staging'
jq '(.published[] | select(.target_branch != "uat").state) = "merged"' "$TEST_API" >"$test_dir/next.json"
mv "$test_dir/next.json" "$TEST_API"
run_expect 2 make -s -C "$test_dir/tool" revert-mr-dry-run "MR_URL=$url"
output_has 'would apply label Reverted to !1'
jq -e '.labels == []' "$TEST_API" >/dev/null
run_expect 2 make -s -C "$test_dir/tool" revert-mr "MR_URL=$url"
output_has 'MR !3 also contains commits outside this revert'
jq -e '(.labels | sort) == ["1","2"] and (.published | length == 3)' "$TEST_API" >/dev/null

# A squash MR's original commits are only available from its MR head ref.
git restore shared
git switch -qc squash-source uat
printf 'one\n' > one
git add one
git commit -qm 'Squash part one'
squash_first="$(git rev-parse HEAD)"
printf 'two\n' > two
git add two
git commit -qm 'Squash part two'
squash_head="$(git rev-parse HEAD)"
squash_base="$(git rev-parse uat)"
git switch -q uat
git commit --allow-empty -qm uat-before-squash
git merge --squash squash-source >/dev/null
git commit -qm 'Squash feature'
squash_pick="$(git rev-parse HEAD)"
git switch -q develop
git reset -q --hard origin/develop
git cherry-pick "$squash_pick" >/dev/null
squash_sha="$(git rev-parse HEAD)"
[[ "$squash_sha" != "$squash_pick" ]]
git push -q origin develop uat "$squash_head:refs/merge-requests/4/head"
git clone -q "$TEST_URL.git" "$test_dir/squash-clone"
sed "s|$test_dir/clone|$test_dir/squash-clone|" "$config" >"$test_dir/squash.conf"
jq -n --arg url "$TEST_URL/-/merge_requests/4" --arg sha "$squash_sha" --arg base "$squash_base" \
  --arg head "$squash_head" --arg first "$squash_first" '
  {mrs:{"4":{state:"merged", iid:4,target_branch:"develop",target_project_id:42,web_url:$url,
             squash_commit_sha:$sha,diff_refs:{base_sha:$base,head_sha:$head}}},
   commits:{"4":[{id:$head},{id:$first}]},published:[],labels:[]}' >"$TEST_API"
run_expect 0 "$test_dir/tool/revert-mr.sh" --config "$test_dir/squash.conf" --mr 4 --apply
output_has "develop: commits to revert $squash_sha"
output_has "uat: commits to revert $squash_pick"
jq -e '([.published[].target_branch] | sort) == ["develop","uat"]' "$TEST_API" >/dev/null
git fetch -q origin
[[ -z "$(git ls-tree origin/revert/mr-4/uat one two)" ]]
[[ -z "$(git ls-tree origin/revert/mr-4/develop one two)" ]]
assert_clean_up

# A fast-forward MR can be promoted as a combined patch or already reverted.
git switch -qc fast-forward develop
ff_base="$(git rev-parse HEAD)"
printf 'feature a\n' > ff-a
git add ff-a
git commit -qm 'Fast-forward A'
ff_first="$(git rev-parse HEAD)"
printf 'feature b\n' > ff-b
git add ff-b
git commit -qm 'Fast-forward B'
ff_head="$(git rev-parse HEAD)"
git branch -f develop "$ff_head"
git switch -q uat
git diff "$ff_base" "$ff_head" | git apply --index
git commit -qm 'Promote combined fast-forward patch'
ff_squash="$(git rev-parse HEAD)"
git switch -qC staging origin/staging
git cherry-pick "$ff_first" >/dev/null
git revert --no-edit HEAD >/dev/null
git switch -q main
printf 'modified cherry-pick\n' > ff-a
git add ff-a
git commit -qm 'Adapt feature for main' -m "(cherry picked from commit $ff_first)"
git push -q origin develop staging uat main
jq -n --arg url "$TEST_URL/-/merge_requests/5" --arg base "$ff_base" \
  --arg head "$ff_head" --arg first "$ff_first" '
  {mrs:{"5":{state:"merged",iid:5,target_branch:"develop",target_project_id:42,web_url:$url,
             merge_commit_sha:$head,diff_refs:{base_sha:$base,head_sha:$head}}},
   commits:{"5":[{id:$head},{id:$first}]},published:[],labels:[]}' >"$TEST_API"
run_expect 2 "$test_dir/tool/revert-mr.sh" --config "$config" --mr 5
output_has "develop: commits to revert $ff_head $ff_first"
output_has "uat: commits to revert $ff_squash"
output_has 'staging | Already reverted in branch history'
output_has 'main | Needs review. Possible cherry-pick with a different patch'
assert_clean_up

printf 'PASS: revert workflow (cherry-pick, squash, conflict, fast-forward, retry, labels, Make)\n'
