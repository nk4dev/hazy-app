# Hazy UI デザイン仕様（Flutter 統一リファレンス）

Flutter 版 **Hazy** アプリの UI を、Web 版（`apps/hazy`）と統一するための仕様書です。
API 仕様は [`docs/ai/flutter/README.md`](./flutter/README.md) を参照してください。

一次ソース:
- デザイントークン: `apps/hazy/src/app/globals.css`
- フォント / テーマカラー: `apps/hazy/index.html`
- ブランドロゴ: `apps/hazy/src/components/hazy-mark.tsx`
- ナビゲーション / ルーティング: `apps/hazy/src/routes/router.tsx`, `apps/hazy/src/components/layout/`
- 各画面コンポーネント: `apps/hazy/src/components/**`, `apps/hazy/src/pages/sign-in.tsx`
- 文言（en / ja）: `apps/hazy/messages/en.json`, `apps/hazy/messages/ja.json`

---

## 1. デザインコンセプト: Nocturne

Hazy は **ダークテーマ専用（Nocturne）**。ライトモード切り替えはありません。
Flutter の `ThemeData` では `Brightness.dark` 固定とし、`themeMode: ThemeMode.dark` を使用します。

- 落ち着いた深いネイビーブラックの背景（`#0F101A`）
- 影（elevation）より **面の色差 + 極細リング（1px / `foreground` 16%）** で階層を表現
- アクセントは柔らかいラベンダーパープル（`#9184D9`）
- モバイルファーストの大きめタップ領域（40–48dp）と丸みのあるシェイプ

---

## 2. カラートークン

### 基本パレット

| トークン (`globals.css`) | 値 (CSS) | Flutter (`Color`) | 用途 |
|---|---|---|---|
| `--background` | `#0f101a` | `Color(0xFF0F101A)` | アプリ全体背景、AppBar/BottomBar 背景 |
| `--foreground` | `#e9e9ed` | `Color(0xFFE9E9ED)` | 主要テキスト・アイコン |
| `--card` | `#161826` | `Color(0xFF161826)` | カード・表面（`hz-surface`）・検索バー背景 |
| `--card-foreground` | `#e9e9ed` | `Color(0xFFE9E9ED)` | カード内テキスト |
| `--popover` | `#1c1e2c` | `Color(0xFF1C1E2C)` | ドロップダウン・ダイアログ・ボトムシート背景 |
| `--popover-foreground` | `#e9e9ed` | `Color(0xFFE9E9ED)` | ポップオーバー内テキスト |
| `--primary` | `#9184d9` | `Color(0xFF9184D9)` | 主要 CTA、アクティブタブ背景、フォーカス枠、ブランド |
| `--primary-foreground` | `#161826` | `Color(0xFF161826)` | Primary ボタン上のテキスト・アイコン |
| `--secondary` | `#232532` | `Color(0xFF232532)` | セカンダリ背景、タグチップ、アイコン土台、サムネ未設定背景、ユーザー吹き出し |
| `--secondary-foreground` | `#e9e9ed` | `Color(0xFFE9E9ED)` | Secondary 上のテキスト |
| `--muted` | `#232532` | `Color(0xFF232532)` | 非強調背景 |
| `--muted-foreground` | `#e9e9ed` 55% | `Color(0x8CE9E9ED)` | 補助テキスト、ドメイン、読了時間、プレースホルダ |
| `--accent` | `#9184d9` | `Color(0xFF9184D9)` | アクセント（primary と同値） |
| `--accent-2` | `#a7a1db` | `Color(0xFFA7A1DB)` | 補助アクセント |
| `--destructive` | `oklch(0.704 0.191 22.216)` | `Color(0xFFFF6467)` 相当 | 削除・解除・サインアウト・エラー表示 |
| `--border` / `--input` | `#e9e9ed` 16% | `Color(0x29E9E9ED)` | 区切り線・カードリング・入力枠（区切り線は 60–70% 程度に薄める箇所も多い） |
| `--ring` | `#9184d9` | `Color(0xFF9184D9)` | フォーカスリング |

### 補助 / ブランド拡張カラー

| トークン | 値 | Flutter | 用途 |
|---|---|---|---|
| `--accent-100` | `#f5f4ff` | `Color(0xFFF5F4FF)` | 「今日の3本」番号バッジ文字色 |
| `--accent-800` | `#423a6a` | `Color(0xFF423A6A)` | 「今日の3本」カードの枠リング、番号バッジ背景 |
| `--accent-900` | `#2b2741` | `Color(0xFF2B2741)` | 濃いアクセント面 |
| `--neutral-100` | `#f3f5fe` | `Color(0xFFF3F5FE)` | 明るいニュートラル |
| `--neutral-800` | `#3f424d` | `Color(0xFF3F424D)` | チャート補助 |
| `--neutral-900` | `#292b31` | `Color(0xFF292B31)` | 濃いニュートラル |
| `--chart-1` | `#9184d9` | `Color(0xFF9184D9)` | ロゴ上三角・チャート主色 |
| `--chart-2` | `#7a6cc9` | `Color(0xFF7A6CC9)` | ロゴ右下三角・チャート |
| `--chart-3` | `#b5abfc` | `Color(0xFFB5ABFC)` | ロゴ左下三角・チャート |

---

## 3. タイポグラフィ

- **英語 (en)**: `Inter`（ウェイト: `400`, `500`, `600`）、`line-height: 1.6`
- **日本語 (ja)**: `Noto Sans JP`（ウェイト: `400`, `500`）+ フォールバック `Inter`、`line-height: 1.8`
- `google_fonts` を使うか、フォントをバンドルして `locale` に応じて切り替える。

### テキストスケール（Web 準拠）

| 用途 | サイズ | ウェイト | 備考 |
|---|---|---|---|
| ページ見出し（H1） | `24` (Library / Ask / Collections / Settings) / `22` (Read later) / `26` (Item detail) | `500` (Medium) | `letterSpacing: -0.3` 程度 |
| ヘッダーロゴ文字 "Hazy" | `17` | `500` | `letterSpacing: -0.2` |
| スレッド見出し | `18` | `500` | 1行省略（ellipsis） |
| カード/リストタイトル | `14` (Grid card) / `14.5` (List row) | `500` | 最大2行（`maxLines: 2`）, `height: 1.35` |
| 本文（Ask 回答 / Item 詳細） | `16` (Ask 回答) / `15` (Item 要約・説明 / ユーザー発言) | `400` | `height: 1.6` (en) / `1.8` (ja) |
| 要約プレビュー（リスト行） | `13` | `400` | `foreground` 75%、最大2行 |
| メタ情報（ドメイン・読了時間・相対日時） | `12` | `400` | `mutedForeground` |
| セクションラベル（`hz-eyebrow`） | `10.5` | `500` | 大文字、`letterSpacing: 0.84` (0.08em)、`mutedForeground` |
| タグチップ | `10.5` | `400` | `secondary` 背景、ピル型 |
| ボトムバーラベル | `11` | `400` | 非アクティブは `mutedForeground`、アクティブは `foreground` |
| 入力欄（モバイル） | `16` | `400` | iOS の自動ズーム防止兼視認性 |

---

## 4. 角丸・スペーシング・モーション

### 角丸（`--radius: 0.625rem` = 10px ベース）

| トークン | 計算値 | 主な使用箇所 |
|---|---|---|
| `radius-sm` | `6px` | 小さいボタン / バッジ内要素 |
| `radius-md` | `8px` | Favicon コンテナ（`size-8` = 32px, `rounded-lg`）、入力欄 |
| `radius-lg` | `10px` | デフォルトボタン、通常入力欄、サムネ（詳細画面） |
| `radius-xl` | `14px` | `hz-surface` カード、検索バー、リスト行のハイライト、設定コンテナ |
| `radius-2xl` | `18px` | ボトムシート上角（`topLeft` / `topRight`）、サインインカード、ユーザー吹き出し |
| `full` (Pill) | `999px` | 「リンクを保存」ボタン、中央 FAB、タグチップ、アクティブタブのピル背景、「さらに読み込む」ボタン |

### スペーシング & フレーム（`hz-page`）

- 画面左右パディング: モバイル `16px`、タブレット/デスクトップ `24px`（グリッド時は最大 `48px`）
- 画面上パディング: モバイル `24px`、デスクトップ `40px`（Ask トップは `56px`）
- 画面下パディング: `40px` + ボトムタブバー分（`64px` + SafeArea bottom）
- セクション間余白: タイトル下 `16–20px`、フォーム下 `40px`
- リスト行パディング: 縦 `14px`、横 `12px`

### 共通スタイルクラス（Flutter 部品の対応）

| Web クラス | 見た目 | Flutter 実装目安 |
|---|---|---|
| `.hz-surface` | `card` 背景 + `1px` `border` の内側リング + `radius-xl (14)` | `Container` + `BoxDecoration(color: card, borderRadius: 14, border: Border.all(color: border))` |
| `.hz-rule` | 左右端が透明にフェードする `1px` 水平線 | `LinearGradient` (`transparent → border → border → transparent`) |
| `.hz-eyebrow` | `10.5px` Medium, 大文字, `letterSpacing: 0.84`, `mutedForeground` | 共通 `EyebrowText` ウィジェット |
| `.hz-interactive` | タップ時 `scale(0.985)` + `secondary 60%` 背景（150ms） | `InkWell` または `AnimatedScale` + 背景 tint |

### アニメーション

- **`hz-rise`（要素登場）**: `opacity: 0 → 1`, `translateY: 6px → 0`, `260ms`, `Cubic(0.2, 0.7, 0.2, 1)`。
  リスト先頭 12 件程度まで `index * 25ms` でスタッガー。
- **`hz-breathe`（待機/思考中）**: `opacity: 0.45 ↔ 1`, `scale: 0.92 ↔ 1`, `1600ms`, `easeInOut` 繰り返し。
- `MediaQuery.disableAnimations`（reduced motion）時は無効化する。

---

## 5. ブランドロゴ（`HazyMark`）

`viewBox="0 0 24 24"` の三角形を組み合わせたロゴ + ドロップシャドウ（`rgba(145,132,217,0.5)` blur `8`）。

```text
上三角:    (12, 3)     - (16.75, 11.25) - (7.25, 11.25)  fill: #9184D9
右下三角:  (16.75,11.25) - (21.5, 19.5)   - (12, 19.5)     fill: #7A6CC9
左下三角:  (7.25, 11.25) - (12, 19.5)     - (2.5, 19.5)    fill: #B5ABFC
中央逆三角:(7.25, 11.25) - (16.75, 11.25) - (12, 19.5)     stroke: #9184D9, width: 1.1
```

使用サイズ:
- ヘッダー: `20×20`
- 連携承認画面: `28×28`
- サインイン画面: `36×36`

Flutter では `CustomPainter` または `flutter_svg` で再現する。

---

## 6. ナビゲーション構造

Web 版はモバイル幅（`< 640px`）で上部ヘッダーを隠し、**下部タブバー** に全導線を集約しています。
Flutter（モバイル）はこの下部タブバー構造をそのまま採用します。

### モバイル下部タブバー（高さ `64px` + SafeArea bottom）

- 背景: `background` 90% + 背景ぼかし（`BackdropFilter` sigma ~12）
- 上ボーダー: `1px` `border` 70%
- **5 スロット構成（左 → 右）**:
  1. **Library（ライブラリ）**: アイコン `library` → `/library`
  2. **Ask（聞く）**: アイコン `sparkle` → `/ask`
  3. **中央「+」ボタン（リンクを保存）**: `48×48` 円形、`primary` 背景、`primaryForeground` アイコン、`Plus (24)`、シャドウ `primary` 25%、タップで `scale(0.90)` → 保存ダイアログ/シートを開く
  4. **Read later（後で見る）**: アイコン `listChecks` → `/read-later`
  5. **Menu（メニュー）**: アイコン `menu` → ボトムシートを開く

- アクティブ状態:
  - アイコン背景に **幅 `56px` × 高さ `32px` のピル**（`primary` 15%）
  - アクティブアイコン色: `primary`
  - アクティブラベル色: `foreground`
  - 非アクティブアイコン/ラベル色: `mutedForeground`

### Menu ボトムシート

- 上角 `radius-2xl (18px)`、`popover` 背景、中央上部にドラッグハンドル（幅 `40px` × 高さ `4px`、`border` 色、角丸ピル）
- 上段リンク（各行高さ `56px`、左アイコン `20` + ラベル `16` + 右 `chevronRight`）:
  - Collections（コレクション） → `/collections`
  - Settings（設定） → `/settings/language`
  - Connected apps（連携アプリ） → `/settings/connections`
- 区切り線（`border` 70%）
- **Profiles 切り替えチップ**（1件以上ある場合）:
  - ラベル: `Profiles`（`11px` Medium `mutedForeground`）
  - 横並び `Wrap` のピルチップ。アクティブは `border: primary/50`, `bg: primary/10`, `text: primary` + チェックアイコン
- **アカウント行**: アバター（`24×24` 円形 または `circleUser`）+ 表示名/メール + 右 `chevronRight` → アカウント/プロファイル管理モーダル
- **Sign out 行**: `destructive` 色、`logOut` アイコン

### デスクトップ / タブレット幅（`>= 640px`）

- 上部スティッキーヘッダー（高さ `56px`、`background` 80% + blur、`border` 70% 下線）:
  - 左: `HazyMark (20)` + `Hazy` + プロファイル切替ピルボタン（アバター + プロファイル名 + 上下矢印）
  - 中央左: テキストタブ（`Ask` / `Library` / `Collections` / `Read later`）。アクティブ時は下に `2px` の `primary` ライン
  - 右: 設定アイコンボタン + 「リンクを保存」ピルボタン（`primary`）

---

## 7. 画面別レイアウト仕様

アイコンは Web 版で `lucide-react` を使用しています（Flutter では `lucide_icons` 等の互換パッケージ推奨）。

### 7.1 サインイン画面（`/sign-in`）
- 画面中央に `max-width: 384px` のカード（`card` 背景、`border`、`rounded-2xl`、padding `32px`）
- 上から:
  - `HazyMark (36)`
  - タイトル `Hazy`（`20px` Medium）
  - 説明文（`14px` `mutedForeground`）
  - `Continue with GitHub` ボタン（幅いっぱい、`lg` サイズ、`primary`）

### 7.2 ライブラリ画面（`/library`）
- ヘッダー行: 左に `Library`（`24px` Medium）+ 件数（`12px` `mutedForeground`）。右に「選択」ボタン + **リスト/グリッド切替トグル**（`secondary/60` 背景の角丸 `8px` パック）
- スティッキー検索バー: 高さ `44px`、`card` 背景、`radius-xl (14)`、左に `Search` アイコン、入力中は右にクリア（`X`）ボタン
  - フォーカス時ヒント表示: `domain:example.com や tag:research で絞り込めます`（`11px` `mutedForeground`）
- **リスト表示（`ItemRow`）**:
  - 左: `32×32` `rounded-lg` `secondary` 土台の中に Favicon（`16px`、取得失敗時は `Globe` アイコン）
  - 中央: タイトル（`14.5px` Medium 最大2行）、ドメイン・読了時間（`· X min`）・エラー（`· fetch failed`）、要約プレビュー（`13px` `foreground 75%` 最大2行）、タグ最大4個（ピル、`10.5px`）
  - 右: `ArrowUpRight` アイコン（`mutedForeground 60%`）
- **グリッド表示（`ItemCard`）**:
  - モバイル 2 列、gap `12px`（タブレット 3 列、PC 4–6 列）
  - `hz-surface`（`card` 背景 + `border` リング + `radius-xl (14)`）
  - 上部: `16:9` の `ogImageUrl`（なければ `secondary` 背景の中央に Favicon `28px`）
  - 下部 padding `14px`: タイトル（`14px` Medium 最大2行）、ドメイン/読了時間（`12px` `mutedForeground`）、タグ最大3個
- **選択モード（一括エクスポート）**:
  - 選択中カード/行にチェックボックス + `primary` リング
  - 1件以上選択時は下部固定バー（選択件数 / すべて選択 / 解除 / エクスポートメニュー）
- 空状態: `hz-surface` 内に `48×48` 円形 `secondary` 背景 + `Inbox` アイコン + 案内文
- ページング: 下部中央にアウトラインのピルボタン（`さらに読み込む`）

### 7.3 アイテム詳細画面（`/item/:id`）
- 最大幅 `672px` (`max-w-2xl`)
- 上から順:
  1. Favicon (`22px`) + サイト名（インライン編集可、タップで `domain:` 検索）+ 読了時間（`Clock` アイコン + `X min`）
  2. タイトル（`26px` Medium、インライン編集可）
  3. サムネイル（最大高 `320px`、`radius-md`、右上に編集 `Pencil` ボタン）。未設定時は `サムネイルURLを追加` ゴーストボタン
  4. 取得エラー時は `secondary` 背景の角丸メッセージボックス
  5. `description`（`15px` `foreground 90%`）
  6. `要約` セクション（ラベル `12px` `mutedForeground` + インライン編集可能テキスト）
  7. `タグ` エディタ（`secondary` バッジ + 削除 `X` + 追加インライン入力、タップで `tag:` 検索）
  8. アクションボタン群（`Wrap` 折り返し、`gap: 8px`、`sm` サイズ）:
     - `元のページを開く`（`primary` / `ExternalLink`）
     - `Note で開く`（`outline` / `NotebookPen`）
     - `後で見るに追加`（`outline` / `Clock`）
     - `コレクションに追加`（`outline`）
     - `プロファイル`（`outline` / `Users`）
     - `エクスポート`（`outline`）
     - `画像をダウンロード`（`x.com` / `twitter.com` のみ、`outline` / `Download`）
     - `情報を再取得`（`outline` / `RefreshCw`）
     - 削除（`outline` / `destructive` 色 `Trash2`）

### 7.4 リンクを保存ダイアログ / シート
- タイトル: `リンクを保存`
- URL 入力欄 + `貼り付け` アウトラインボタン（クリップボードから貼付）
- `x.com` / `twitter.com` の URL 入力時は `fxtwitter` で開くヒントリンクを表示
- 保存ボタンは取得中スピナーを表示し、`ページ情報を取得しています…` と案内（タイムアウト ~8s 想定）
- 成功時は保存した `/item/:id` へ遷移し、トーストで通知

### 7.5 Ask トップ画面（`/ask`）
- 最大幅 `672px`
- タイトル `聞く`（`24px` Medium）
- 質問入力カード（`hz-surface`、フォーカス時 `primary 60%` の `2px` リング）:
  - 添付済みコレクションチップ（任意）
  - 左に `Search` アイコン（`primary` 色）+ 入力欄（`16px`、`@` でコレクションを添付）
  - 区切り線（`border 70%`）の下: 左にヒント文（`11.5px` `mutedForeground`）、右に `primary` のピル型送信ボタン（`ArrowUp` アイコン）
- `最近の質問`（`hz-eyebrow`）:
  - スレッド行（高さ `48px`、`MessageCircleQuestion` アイコン + タイトル1行省略 + 右に相対日時 `12px`）

### 7.6 Ask スレッド画面（`/ask/:threadId`）
- ヘッダー: 戻るボタン（`ChevronLeft`）+ スレッドタイトル（`18px` Medium 1行省略）+ プロファイル切替 + 削除ボタン
- ユーザー発言: 右寄せ、`secondary` 背景、角丸 `18px`（右下のみ `6px`）の吹き出し、`15px`
- アシスタント回答:
  - 左揃え、`Sparkle` アイコン（`primary` 15% の `24×24` 円）+ `hz-eyebrow`（`primary` 色）
  - 回答本文（`16px`、`line-height: 1.6 / 1.8`）
  - 引用元（`citations`）がある場合: `hz-eyebrow`（`ライブラリから`）+ `hz-surface` 内に `border 70%` で区切ったリスト行（順位バッジ `20×20` `secondary` + タイトル + ドメイン + `ArrowUpRight`）。**件数が可変長のため横並びチップではなく縦リストにする**
- 下部スティッキー入力バー: 背景から上方向グラデーション（`background 70% → transparent`）、`hz-surface` 入力欄 + 円形 `primary` 送信ボタン

### 7.7 後で見る画面（`/read-later`）
- メインカラム:
  - タイトル `後で見る`（`22px` Medium）+ `件数 · 合計分`（`12px` `mutedForeground`）
  - サブタイトル（`14px` `mutedForeground`）
  - **今日の3本**カード: `card` 背景、`1px` の `--accent-800 (#423A6A)` 枠リング、見出しは `Sparkle` + `primary` 色 `10.5px` 大文字。各アイテムは `secondary` 背景の角丸 `8px` 行、左に `--accent-800` 背景 / `--accent-100` 文字の番号バッジ（`20×20`）、右に Favicon
  - **5分あれば** / **腰を据えて** セクション: 見出しは `10.5px` 大文字 `mutedForeground`、行は下線（`border 60%`）区切り、右に `また今度`（Clock）/ `読んだ`（Check）のゴーストボタン
- サイド（モバイルでは下部）:
  - `この一週間`: 7 本の縦棒チャート（`secondary` 背景、最小高さ 6%）+ `既読 / 保存` テキスト
  - `hz-rule` 区切り線
  - 通知トグルスイッチ（UI のみ、サーバー送信は未実装）
  - 安心メッセージ（`読まなくても大丈夫です。ライブラリからは消えません。`）

### 7.8 コレクション一覧 / 詳細（`/collections`, `/collections/:id`）
- **一覧**: モバイル 2 列グリッド（PC 3 列）、gap `12px`。`card` 背景 + `radius-md`。
  - サムネイル（`16:10`）は内包アイテムの `ogImageUrl` 最大4枚のモザイク:
    - 0枚: `secondary` 背景に `Layers` アイコン
    - 1枚: 全面表示
    - 2枚: 左右2分割
    - 3枚: 上1枚（全幅）+ 下2枚
    - 4枚: 2×2 グリッド（gap `2px`）
  - 下部 padding `12px`: 名前（`14px` Medium 1行省略）+ 件数（`12px` `mutedForeground`）
- **詳細**: 上にプレビュー画像、タイトル + プロファイル切替 + AI要約 + エクスポート + 表示切替、要約カード（`card` 背景 + `border 60%`）、アイテムのリスト/グリッド表示。

### 7.9 設定画面（`/settings/language`, `/settings/connections`）
- 最大幅 `576px` (`max-w-xl`)
- タイトル `設定`（`24px` Medium）
- セグメント切替ナビ: `secondary/60` 背景、padding `4px`、角丸 `14px`。アクティブ項目は `card` 背景 + `border` リング
- **言語設定**: `hz-eyebrow` + `hz-surface` リスト（`border 70%` 区切り、各行高さ `48px`、右に選択中の `Check` アイコン `primary`）
  - 表示言語: `English` / `日本語`
  - 回答・要約: `表示言語に合わせる` / `保存したページに合わせる`
- **連携アプリ**: `hz-surface` リスト（Favicon + アプリ名 + ドメイン・最終利用 + `destructive` ピル型 `解除` ボタン）

---

## 8. Flutter 実装チェックリスト

1. `ThemeData.dark(useMaterial3: true)` をベースに上記 `ColorScheme`・`cardTheme`・`inputDecorationTheme`・`elevatedButtonTheme`・`outlinedButtonTheme`・`bottomSheetTheme`・`dialogTheme` を定義する。
2. 共通コンポーネントを切り出す:
   - `HazyMark`（三角形ロゴ）
   - `HzSurface`（`card` 背景 + `1px` `border` リング + `radius 14`）
   - `HzEyebrow`（`10.5px` 大文字ラベル）
   - `HzRule`（フェード水平線）
   - `HzFavicon`（読み込み失敗時 `Globe` フォールバック）
   - `HzBottomNav`（中央 `+` ボタン付きの 5 スロット下部バー）
3. `en` / `ja` のローカライズ文言は `apps/hazy/messages/en.json` / `ja.json` に合わせる。
4. タップ時のフィードバック（`scale 0.985` / FAB `0.90`）と `hz-rise` 登場アニメーションを実装する（`MediaQuery.disableAnimations` を尊重）。
5. サーバー応答のエラー・トースト（スナックバー）は下部タブバーと被らない位置（`bottom: 76 + safeAreaBottom` 相当）に表示する。
