#!/usr/bin/env bash
#
# 短縮リンクを 1 本足す (と、全部を作り直す)。
#
# なぜ要るか: 長い URL をそのまま渡すと、チャットやメールに貼ったとき
# 生の base64 が 300 字並ぶ (52 の docs/38)。短い名前で渡せるようにする。
#
# **サーバは持たない。** 対応表は links.tsv そのもので、転送ページは
# GitHub Pages が配る静的ファイル。止まる所も課金も監視も無い (52 の docs/39)。
#
#   ./doShort.sh fence/circuit/led "https://…#circuit/dGl0…" "図01 LED"
#                                     1 本足して、全部を作り直す
#   ./doShort.sh --build              links.tsv から作り直すだけ
#   ./doShort.sh --list               いまある短縮を並べる
#   ./doShort.sh -h                   この説明を出す
#
# 消すときは links.tsv の行と、その道のディレクトリを手で消す
# (作り直しは足す側しか見ないので、消し忘れると転送ページだけ残る)。
set -euo pipefail

cd "$(dirname "$0")"
self="$(basename "$0")"

LEDGER=links.tsv
SITE=https://s.tommie.jp

# 道に使ってよい字。**ディレクトリを掘るので厳しく見る** — `..` や先頭の /、
# 空白が混ざると、思っていない所にファイルを書くことになる。
readonly PATH_OK='^[A-Za-z0-9][A-Za-z0-9/_-]*$'

die() { echo "$1" >&2; exit 2; }

# HTML に入れてよい形に逃がす。**行き先も題も人が打つ字**なので、そのまま
# 埋めない (52 の docs/38 と同じ理由)。& を先に置き換える。
escape() {
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'
}

# 対応表の中身 (コメントと空行を落とす)。
entries() {
  grep -v '^[[:space:]]*#' "$LEDGER" | grep -v '^[[:space:]]*$' || true
}

# 道を確かめる。**掘る前に見る。**
check_path() {
  [[ "$1" =~ $PATH_OK ]] || die "道に使えない字があります: $1"
  case "$1" in *..*) die "道に .. は使えません: $1" ;; esac
}

# 転送ページを 1 枚書く。**3 通りの保険**を持たせる (52 の docs/39):
# JS が動けば location.replace (履歴に残らない)、止まっていれば meta refresh、
# それも効かなければ押してもらう <a>。
#
# **行き先を JS の字として埋めない。** `<a>` から読み取れば、逃がし方は
# HTML の 1 通りで済む (JS の中で引用符を閉じ損ねる余地を作らない)。
write_page() {
  local where="$1" to="$2" title="$3"
  local to_e title_e
  to_e="$(escape "$to")"
  title_e="$(escape "$title")"

  mkdir -p "$where"
  cat > "$where/index.html" <<HTML
<!doctype html>
<html lang="ja">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title_e}</title>
<meta name="robots" content="noindex">
<link rel="canonical" href="${to_e}">
<!-- doShort.sh が links.tsv から作った転送ページ。手で直さない。 -->
<meta http-equiv="refresh" content="0; url=${to_e}">
<p><a href="${to_e}">${title_e}</a> へ移動します。</p>
<script>location.replace(document.links[0].href)</script>
HTML
}

# 入口の一覧。**何をどこへ飛ばしているかが一目で分かる**ようにしておく。
write_index() {
  {
    cat <<'HTML'
<!doctype html>
<html lang="ja">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>s.tommie.jp — 短縮リンク</title>
<style>
  body { font-family: ui-sans-serif, system-ui, "Hiragino Sans", "Noto Sans JP", sans-serif;
         max-width: 42rem; margin: 2rem auto; padding: 0 1rem; line-height: 1.7; }
  code { font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; }
  li { margin: .3rem 0; }
</style>
<h1>s.tommie.jp</h1>
<p>短縮リンクの置き場。対応表は
  <a href="https://github.com/tommie-jp/s.tommie.jp">リポジトリ</a> の
  <code>links.tsv</code>。</p>
<ul>
HTML
    entries | while IFS=$'\t' read -r where to title; do
      printf '  <li><a href="/%s">%s</a> — %s</li>\n' \
        "$(escape "$where")" "$(escape "$where")" "$(escape "${title:-$to}")"
    done
    printf '</ul>\n'
  } > index.html
}

build() {
  # **呼ぶ側の変数を汚さない。** 読み込みの while は同じ殻で回るので、
  # local を付けないと外の `where` などを書き換えてしまう。
  local count=0 where to title
  while IFS=$'\t' read -r where to title; do
    [ -n "$where" ] || continue
    check_path "$where"
    [ -n "$to" ] || die "行き先がありません: $where"
    write_page "$where" "$to" "${title:-$where}"
    count=$((count + 1))
  done < <(entries)
  write_index
  echo "転送ページを $count 本ぶん作り直しました"
}

case "${1-}" in
  -h|--help) sed -n '3,18p' "$self" | sed 's/^#\( \|$\)//'; exit 0 ;;
  --build) build; exit 0 ;;
  --list)
    entries | while IFS=$'\t' read -r where to title; do
      printf '%-34s %s\n' "$SITE/$where" "${title:-$to}"
    done
    exit 0
    ;;
esac

[ "$#" -ge 2 ] || die "使い方: ./doShort.sh <道> <行き先> [題]  (説明は -h)"

where="$1"
to="$2"
title="${3-$1}"

check_path "$where"
case "$to" in https://*|http://*) ;; *) die "行き先は http(s):// で始めてください: $to" ;; esac

# **同じ道は書き換える** (リンクの行き先を直せるように)。対応表の中の行を
# 入れ替えるだけで、道そのものは変えない。
if entries | cut -f1 | grep -qx "$where"; then
  tmp="$(mktemp)"
  awk -F'\t' -v w="$where" -v t="$to" -v n="$title" \
    'BEGIN{OFS="\t"} /^[[:space:]]*#/ || NF==0 { print; next } $1==w { print w, t, n; next } { print }' \
    "$LEDGER" > "$tmp"
  mv "$tmp" "$LEDGER"
  echo "書き換えました: $where"
else
  printf '%s\t%s\t%s\n' "$where" "$to" "$title" >> "$LEDGER"
  echo "足しました: $where"
fi

build
echo "$SITE/$where"
