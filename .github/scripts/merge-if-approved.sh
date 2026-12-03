#!/usr/bin/env bash
# dev 向けの PR を、次がすべてそろっていれば squash でマージする。どれかが欠けていれば、理由を出して何もしない。
#   - 人 (OWNER / MEMBER / COLLABORATOR) が、いまの先頭のコミットを Approve している
#   - pr.yml の check・review・e2e が、いまの先頭のコミットで成功している。check の中のジョブは、変わった場所に関わらなければ
#     スキップになる (check.yml の changes)。そのときは見ないが、どれを流すかを決める changes は成功していること。
#     e2e は流したときだけ見る。review は Claude のトークンが登録されていないとスキップになり、そのときは見ない
#   - hold / needs-fix のラベルが付いていない
# pr.yml (チェックが終わったとき) と merge.yml (人が Approve したとき) から呼ぶ。順番はどちらが先でもよい。
#
#   GH_TOKEN=... GITHUB_REPOSITORY=owner/repo merge-if-approved.sh <PR 番号>
set -euo pipefail

pr="$1"
repo="$GITHUB_REPOSITORY"

info=$(gh pr view "$pr" -R "$repo" --json baseRefName,headRefOid,isDraft,state,labels)
base=$(jq -r .baseRefName <<<"$info")
head=$(jq -r .headRefOid <<<"$info")

skip() {
  echo "::notice::#$pr はマージしない: $1"
  exit 0
}

[ "$(jq -r .state <<<"$info")" = OPEN ] || skip "開いていない"
[ "$base" = dev ] || skip "dev 向けではない ($base)。main 向けは人が手でマージする"
[ "$(jq -r .isDraft <<<"$info")" = false ] || skip "下書き"

labels=$(jq -r '[.labels[].name] | join(" ")' <<<"$info")
if grep -qwE 'hold|needs-fix' <<<"$labels"; then
  skip "ラベル ($labels) が付いている"
fi

# 人ごとの最後のレビューが、先頭のコミットへの Approve か
approvers=$(gh api --paginate "repos/$repo/pulls/$pr/reviews" | jq -rs --arg head "$head" '
  add
  | map(select(.user.type == "User" and (.author_association | IN("OWNER", "MEMBER", "COLLABORATOR"))))
  | map(select(.state != "COMMENTED"))
  | group_by(.user.login)
  | map(max_by(.submitted_at))
  | map(select(.state == "APPROVED" and .commit_id == $head) | .user.login)
  | join(" ")')
[ -n "$approvers" ] || skip "先頭のコミット (${head:0:7}) を Approve した人がいない。push のあとは Approve し直す"

# pr.yml のジョブの結果 (同じ名前が何度も走っていれば、最後のもの)
runs=$(gh api --paginate "repos/$repo/commits/$head/check-runs" | jq -s 'map(.check_runs) | add')
# そのチェックの結果。一度も走っていなければ「なし」、走っている途中 (結果がまだない) なら「途中」
conclusion_of() {
  jq -r --arg n "$1" 'map(select(.name == $n)) | if length == 0 then "なし" else (max_by(.started_at) | .conclusion // "途中") end' <<<"$runs"
}
# 結合テスト (e2e) が要る PR か。CI と同じ決め方で、変わったファイルから求め直す (e2e はチェックのあとに作られるので、
# まだ作られていないだけのときに「流さない PR」と取り違えないように)
# 名前を変えた・移したファイルは、もとの場所 (previous_filename) も入れる
files=$(gh api --paginate "repos/$repo/pulls/$pr/files" --jq '.[] | .filename, (.previous_filename // empty)')
needs_e2e=$(FILES="$files" ONLY_CHANGED=true GITHUB_OUTPUT=/dev/null "$(dirname "$0")/changed-areas.sh" | sed -n 's/^integration=//p')
# どれを流すかを決めるジョブは、必ず成功していること (失敗すると、ほかのチェックがスキップになって通ってしまうため)
[ "$(conclusion_of "check / changes")" = success ] || skip "check / changes が成功していない。終われば自動でマージする"
for name in "check / check" "check / backend" "check / crawler" "check / admin" e2e review; do
  conclusion=$(conclusion_of "$name")
  # 変わった場所に関わらないチェック・トークンのない review はスキップになる。そのときは見ない
  if [ "$name" = e2e ]; then
    if [ "$needs_e2e" = true ]; then
      [ "$conclusion" = success ] || skip "e2e が要る PR で、e2e が成功していない ($conclusion)。終われば自動でマージする"
    fi
    continue
  fi
  if [ "$conclusion" = skipped ]; then
    continue
  fi
  [ "$conclusion" = success ] || skip "$name が成功していない ($conclusion)。終われば自動でマージする"
done

echo "Approve: $approvers"
# 確かめたあとに push されていたらマージしない (その push の実行に任せる)
gh pr merge "$pr" -R "$repo" --squash --delete-branch --match-head-commit "$head"
