#!/usr/bin/env bash
# Ubuntu + Bash. init writes only to a new /tmp directory. check reads the current lab.
set -euo pipefail
export LC_ALL=C
umask 077

sample_log() {
  cat <<'LOG'
09:00 INFO /docs 1300
09:01 ERROR /cart 100
09:02 WARN /pay 600
09:03 ERROR /pay 80
09:04 ERROR /search 650
09:05   ERROR   /cart 120
09:06 INFO /ERROR 900
09:07 ERROR /pay 95
09:08 ERROR /pay 105
LOG
}

init_lab() {
  local dir
  dir=$(mktemp -d /tmp/linux-review.XXXXXXXX)
  mkdir -- "$dir/source"
  sample_log > "$dir/source/events.log"
  printf 'batch=morning\n' > "$dir/source/.label"
  printf 'linux-review-v1\n' > "$dir/.linux-review"
  cp -- "$0" "$dir/lab.sh"
  printf '%s\n' "$dir"
}

regular() {
  [[ -f "$1" && ! -L "$1" ]]
}

inputs_intact() {
  [[ -d source && ! -L source ]] &&
    regular source/events.log && regular source/.label &&
    sample_log | cmp -s - source/events.log &&
    printf 'batch=morning\n' | cmp -s - source/.label
}

backup_ok() {
  local f
  [[ -d backup && ! -L backup ]] || return 1
  for f in events.log .label; do
    regular "backup/$f" && regular "source/$f" &&
      [[ ! "source/$f" -ef "backup/$f" ]] &&
      cmp -s "source/$f" "backup/$f" || return 1
  done
}

matches() {
  regular "$1" && printf '%s' "$2" | cmp -s - "$1"
}

files_ok() {
  local f
  for f in report/counts.txt report/slowest.txt report/note.txt; do
    regular "$f" && [[ $(stat -c '%a' -- "$f") == 640 ]] || return 1
  done
}

link_ok() {
  [[ -L latest && -f latest && -r latest && $(readlink -- latest) == report/counts.txt ]]
}

archive_list_ok() {
  regular report.tar.gz &&
    tar -tzf report.tar.gz | sort | cmp -s - <(
      printf '%s\n' report/ report/counts.txt report/note.txt report/slowest.txt
    )
}

archive_data_ok() {
  local f
  archive_list_ok || return 1
  for f in report/counts.txt report/slowest.txt report/note.txt; do
    regular "$f" && tar -xOzf report.tar.gz -- "$f" | cmp -s - "$f" || return 1
  done
}

score=0
total=0
test_item() {
  local label=$1 hint=$2
  shift 2
  total=$((total + 1))
  if "$@"; then
    score=$((score + 1))
    printf '[通过] %02d %s\n' "$total" "$label"
  else
    printf '[待改] %02d %s → %s\n' "$total" "$label" "$hint"
  fi
}

report_mode_ok() {
  [[ -d report && ! -L report && $(stat -c '%a' -- report) == 750 ]]
}

check_lab() {
  if ! regular .linux-review || ! grep -qxF linux-review-v1 .linux-review; then
    printf '请先进入 init 生成的练习目录。\n' >&2
    exit 2
  fi
  test_item '两个原始样例文件完好' '若误改了样例，重新 init 后再练。' inputs_intact
  test_item '备份独立且包含隐藏文件' '核对 backup 下两份文件的内容、层级与 inode。' backup_ok
  test_item '按接口统计错误' '只看第二列，按次数降序，每行用一个空格分隔。' \
    matches report/counts.txt $'3 /pay\n2 /cart\n1 /search\n'
  test_item '定位最慢错误' '先过滤 ERROR，再按毫秒数做数值比较。' \
    matches report/slowest.txt $'650 /search\n'
  test_item '交接说明' '检查 env 和 status 的拼写、顺序与末尾换行。' \
    matches report/note.txt $'env=staging\nstatus=ready\n'
  test_item '报告目录权限' '查看 stat -c %a report，目标是 750。' report_mode_ok
  test_item '报告文件权限' '三个普通文件都应为 640。' files_ok
  test_item '相对符号链接' 'readlink latest 应打印 report/counts.txt，且文件可读。' link_ok
  test_item '归档的目录结构' '列出 report.tar.gz，应有一个目录和三个文件。' archive_list_ok
  test_item '归档与当前报告逐字节相同' '修改报告后重新打包，再核对内容。' archive_data_ok
  printf '\n得分 %d/%d\n' "$score" "$total"
  [[ $score == "$total" ]]
}

case "${1:-}" in
  init) init_lab ;;
  check) check_lab ;;
  *) printf '用法为 bash lab.sh init 或 bash lab.sh check\n' >&2; exit 2 ;;
esac
