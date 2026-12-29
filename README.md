# s.tommie.jp

短縮リンクの置き場。`https://s.tommie.jp/fence/circuit/rc` のような短い名前で、
長い URL へ飛ばす。

## サーバは持たない

**対応表は [links.tsv](links.tsv) そのもの**で、転送ページは GitHub Pages が
配る静的ファイル。データベースも API も無いので、止まる所も課金も監視も無い。

```text
  相手が押す
  https://s.tommie.jp/fence/circuit/rc
        │
        ▼
  fence/circuit/rc/index.html を返すだけ
  （中に長い URL が丸ごと書いてある）
        │
        ▼
  行き先へ飛ぶ
```

**`#` から後ろはサーバに届かない**ので、「運ぶ」ことはできない。だから運ばずに、
**転送ページの中に最初から書いておく**。ファイルの中身なら `#` でも何でも
書ける — これが「DNS では無理、ファイルなら可能」の分かれ目。

判断の経緯は 52 の
`docs/39-短縮リンクを静的な転送ページで作る.md`（非公開のメモ置き場）。

## 足しかた

```bash
./doShort.sh fence/circuit/led "https://…#circuit/dGl0…" "図01 LED"
git add -A && git commit -m "add: fence/circuit/led" && git push
```

push から 1 分ほどで `https://s.tommie.jp/fence/circuit/led` が使えるようになる。

| 打ちかた | すること |
| --- | --- |
| `./doShort.sh <道> <行き先> [題]` | 1 本足す（同じ道なら書き換え）。全部を作り直す |
| `./doShort.sh --merge <TSV>` | まとめて足す（`道 / 行き先 / 題` のタブ区切り） |
| `./doShort.sh --build` | `links.tsv` から作り直すだけ |
| `./doShort.sh --list` | いまある短縮を並べる |
| `./doShort.sh -h` | 説明 |

### web から足す

PC が手元に無いときは、GitHub の画面から足せる（スマホのブラウザでもよい）。

1. [Actions の「短縮リンクを足す」](https://github.com/tommie-jp/s.tommie.jp/actions/workflows/add-link.yml)を開き、
   「Run workflow」を押す
2. 名前（`fence/circuit/led`）・長い URL・題を入れて、緑の「Run workflow」を押す
3. 1〜2 分待って <https://s.tommie.jp/new> を開く。**最後に足した短縮リンクが出て、「コピー」で写せる**。下に最近の 20 本が新しい順に並ぶ
   （新しい物が届くと、開いたままでも入れ替わる。スマホではこのページをホーム画面に置くと早い）

中で動くのは同じ `doShort.sh`。**登録済みの名前は、「書き換える」に印を付けないと断る**
（配ったリンクの行き先を、うっかり変えないため）。押せるのは、このリポジトリに書き込める人だけ。

web で足したあとに手元で足すときは、先に `git pull` する。

### tommie-fence の例をまとめて足す

playground の例（100 本超）は、あちらが TSV を出す。

```bash
cd ~/52-tommie-fence/tommie-fence
npm run build --workspace=playground
node packages/playground/scripts/shortLinks.mjs > /tmp/fences.tsv
cd ~/53-s.tommie.jp && ./doShort.sh --merge /tmp/fences.tsv
git add -A && git commit -m "add: tommie-fence の例" && git push
```

**例を直したら流し込み直す。** 道は例のファイル名から作るので、
同じ道の行き先が新しい図に書き換わる（`fence/bread/01-led` は
「その例のいま」を指す）。手で付けた名前（`fence/circuit/rc` など）は
generated な道と重ならないので、そのまま凍ったまま残る。

## links.json — 頁が引くための表

`--build` は転送ページと一緒に [links.json](links.json) を書く。
**行き先の URL が鍵**で、値が短縮リンク。

```json
{ "https://tommie-jp.github.io/tommie-fence/#breadboard/dGl0…": "https://s.tommie.jp/fence/bread/01-led" }
```

playground はこれを読んで、**QR に入れる URL を短いほうに差し替える**
（52 の docs/42）。道ではなく行き先で引くのは、頁の側が道を組み立てられない
ため。同じ行き先に道が 2 本あるときは短いほうを採る。

GitHub Pages は `access-control-allow-origin: *` を返すので、別の出所から
読める。読めなかったときは長い URL のままにするだけで、頁は動く。

**消すときは** `links.tsv` の行と、その道のディレクトリを手で消す
（作り直しは足す側しか見ないので、消し忘れると転送ページだけ残る）。

## 開かれた回数

転送ページは、移る直前に `https://s-count.tommie.jp/c` へ 1 回知らせる（`navigator.sendBeacon`）。
残すのは**日時・リンクの名前・来た元のサイト名だけ**で、IP アドレス・User-Agent・Cookie は残さない。

- 返事は待たないので、受け口が止まっていてもリンクは動く
- 数えないもの: JavaScript の止まっているブラウザ、検索などの機械、広告よけに止められた分
- 結果は <https://stats.tommie.jp/s.html>（管理者だけ。毎時作り直す）

## 名前の付け方

**プロジェクトごとにディレクトリを分ける。** ここは tommie-jp の
どのプロジェクトの短縮にも使う。

```text
fence/play              tommie-fence の playground そのもの
fence/circuit/rc        回路図
fence/bread/led         ブレッドボード図
fence/perf/led          基板図
```

tommie-fence は circuit / breadboard / perfboard の 3 分割が最上位なので、
**種類でもう 1 段掘る**。同じ回路を 3 通りに描いたものが同じ名前で並ぶ。
綴りは短いほう（`bread` / `perf`）— フェンス名を短くする決めに揃える。

名前は**手で付ける**。`aB3dK` のような自動生成ではなく `rc` や `led`。
貼ったときに意味が伝わるほうがよい。

## 気をつける所

| 点 | 実際どうなるか |
| --- | --- |
| リンク 1 本に push が要る | 数が少ないうちは苦にならない |
| 反映まで 1 分ほど | Pages のデプロイ待ち |
| `/rc` は `/rc/` に 1 回転送される | Pages の仕様。最終的なアドレス欄は行き先の URL なので見た目に影響しない |
| 短縮リンクは**そのときの図**を指す | 行き先に図の中身が載っているため。元の例を直しても追随しない |
| 転送ページのソースに長い URL が見える | 隠すものではないので実害なし |

## 置き場の設定（1 回だけ）

| すること | どこで |
| --- | --- |
| CNAME `s` → `tommie-jp.github.io.` | お名前.com の DNS |
| Settings → Pages → Source を `main` / `/ (root)` に | GitHub |
| Settings → Pages → Custom domain に `s.tommie.jp` | GitHub |
| Enforce HTTPS を入れる（証明書が出てから） | GitHub |

[CNAME](CNAME) ファイルはこのリポジトリに入れてある。
