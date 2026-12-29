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
#   ./doShort.sh --merge <TSV>        まとめて足す (道/行き先/題 のタブ区切り)
#   ./doShort.sh --list               いまある短縮を並べる
#   ./doShort.sh -h                   この説明を出す
#
# 消すときは links.tsv の行と、その道のディレクトリを手で消す
# (作り直しは足す側しか見ないので、消し忘れると転送ページだけ残る)。
set -euo pipefail

# 並べ替えの順を、手元と GitHub Actions で揃える (違うと links.json が毎回入れ替わる)。
export LC_ALL=C.UTF-8

cd "$(dirname "$0")"
self="$(basename "$0")"

LEDGER=links.tsv
SITE=https://s.tommie.jp
# 開かれた回数の受け口 (52 の deploy/s-count)。**返事は待たない** — 止まっていてもリンクは動く。
COUNT=https://s-count.tommie.jp/c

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
  case "$1" in
    *..*) die "道に .. は使えません: $1" ;;
    */|*//*) die "道の / の使い方が違います: $1" ;;
    new|new/*) die "new は「最後に足した短縮リンク」のページが使っています: $1" ;;
  esac
}

# 対応表の 1 行に収まる字か。**タブと改行は列と行の区切り**なので、混ざると別の行を壊す。
check_field() {
  case "$2" in
    *[[:cntrl:]]*) die "$1にタブや改行は使えません" ;;
    *\\*) die "$1に \\ は使えません" ;;
  esac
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
<script>
try {
  navigator.sendBeacon('${COUNT}?p=' + location.pathname.replace(/^\/+|\/+(index\.html)?\$/g, '')
    + '&r=' + (document.referrer.split('/')[2] || '-'))
} catch (e) { /* 数えられなくても、移るほうは続ける */ }
location.replace(document.links[0].href)
</script>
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
  <code>links.tsv</code>。新しいものから並べています。</p>
<p>リンクが開かれた回数を数えています。残すのは日時・リンクの名前・来た元のサイト名だけで、
  IP アドレスと Cookie は使いません。</p>
<ul>
HTML
    # 新しいものから。対応表は、足した (書き換えた) 物ほど後ろにある。
    entries | tac | while IFS=$'\t' read -r where to title; do
      printf '  <li><a href="/%s">%s</a> — %s</li>\n' \
        "$(escape "$where")" "$(escape "$where")" "$(escape "${title:-$to}")"
    done
    printf '</ul>\n'
  } > index.html
}

# 1 本を対応表へ。**同じ道は書き換える** (リンクの行き先を直せるように)。
# 対応表の中の行を入れ替えるだけで、道そのものは変えない。
# **作り直しはしない** — まとめて足すときに 1 本ごとに全部を作り直すと、
# 本数の 2 乗で時間がかかる。呼んだ側が最後に build する。
upsert() {
  local where="$1" to="$2" title="$3" tmp
  check_path "$where"
  case "$to" in https://*|http://*) ;; *) die "行き先は http(s):// で始めてください: $to" ;; esac
  case "$to" in *' '*) die "行き先に空白は使えません" ;; esac
  check_field "行き先" "$to"
  check_field "題" "$title"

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
}

# まとめて足す。**作る側 (playground) が出した TSV を流し込む**ための口
# (52 の docs/42)。例が 100 本を超えるので、1 本ずつ打つ形では回らない。
merge() {
  local file="$1" where to title count=0
  [ -f "$file" ] || die "そんなファイルはありません: $file"
  while IFS=$'\t' read -r where to title; do
    case "$where" in ''|\#*) continue ;; esac
    [ -n "$to" ] || die "行き先がありません: $where"
    upsert "$where" "$to" "${title:-$where}" > /dev/null
    count=$((count + 1))
  done < "$file"
  echo "対応表に $count 本を流し込みました"
  build
}

# 頁が「自分の URL に短縮はあるか」を引くための表。**行き先が鍵**
# (道は頁の側が組み立てられないので、URL そのもので引く。52 の docs/42)。
# 同じ行き先に道が 2 本あるときは**短いほうを採る**。
write_links_json() {
  local where to title
  {
    printf '{\n'
    entries | while IFS=$'\t' read -r where to title; do
      printf '%s\t%s\n' "$to" "$SITE/$where"
    done | sort -t$'\t' -k1,1 -k2,2 | awk -F'\t' '
      function esc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return s }
      $1 == seen { next }                     # 同じ行き先の 2 本目以降 (長いほう) は捨てる
      { if (n++) printf ",\n"; printf "  \"%s\": \"%s\"", esc($1), esc($2); seen = $1 }
      END { if (n) printf "\n" }
    '
    printf '}\n'
  } > links.json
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
  write_links_json
  echo "転送ページを $count 本ぶん作り直しました (links.json も)"
}

case "${1-}" in
  -h|--help) sed -n '3,19p' "$self" | sed 's/^#\( \|$\)//'; exit 0 ;;
  --build) build; exit 0 ;;
  --merge) [ "$#" -ge 2 ] || die "使い方: ./doShort.sh --merge <TSV>"; merge "$2"; exit 0 ;;
  --list)
    entries | while IFS=$'\t' read -r where to title; do
      printf '%-34s %s\n' "$SITE/$where" "${title:-$to}"
    done
    exit 0
    ;;
esac

[ "$#" -ge 2 ] || die "使い方: ./doShort.sh <道> <行き先> [題]  (説明は -h)"

# 1 本だけ足した (書き換えた) ときは、対応表の最後へ移す。**並びの後ろほど新しい**
# (まとめて流し込む --merge では動かさない。手で足した物が例の下に埋もれる)。
move_last() {
  local tmp
  tmp="$(mktemp)"
  awk -F'\t' -v w="$1" '$1==w { kept=$0; next } { print } END { print kept }' "$LEDGER" > "$tmp"
  mv "$tmp" "$LEDGER"
}

# 最後に足した 1 本と、最近の 20 本。new/index.html が読んで、コピーの釦と一緒に出す (スマホ用)。
write_latest() {
  jq -n --arg link "$SITE/$1" --arg title "$2" --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg site "$SITE" --rawfile rows <(entries | tac | sed -n '1,20p') \
    '{link: $link, title: $title, at: $at,
      recent: [$rows | split("\n")[] | select(. != "") | split("\t") | {link: ($site + "/" + .[0]), title: (.[2] // .[0])}]}' \
    > latest.json
}

upsert "$1" "$2" "${3-$1}"
move_last "$1"
build
write_latest "$1" "${3-$1}"
echo "$SITE/$1"
