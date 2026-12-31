# Hazy 技術スタック・スキーマ・API リファレンス

他プロジェクト（および他プロジェクトで動作する AI エージェント）から Hazy のコード・API・データモデルを参照・連携するためのリファレンスドキュメント。

> 正本（Single Source of Truth）:
> - DB スキーマ: `packages/db/src/schema.ts`
> - API ルーティング: `apps/api/src/app.ts` / `apps/api/src/routes/*.ts`
> - Wire DTO 型: `packages/api-client/src/types.ts`
> - 型付きクライアント: `packages/api-client/src/client.ts`

---

## 1. モノレポ構成・技術スタック

Turborepo + `pnpm`（`pnpm@12.29.0`）で構成。4 つの独立した Cloudflare Workers（Hono API ×1 + Vite SPA Static Assets ×3）と Neon Postgres で稼働する。

| パッケージ / アプリ | 名前 / 種別 | 本番ドメイン | 開発ポート | 主な用途 |
|---|---|---|---|---|
| `apps/api` | `api` (Cloudflare Worker `hazy-api`) | `https://api.hz.nknighta.me` | `:8787` | 統合 Hono バックエンド（Better Auth `/api/auth/*`, `/v1/**`, `/v1/note/*`） |
| `apps/hazy` | `hazy` (Static Assets) | `https://hz.nknighta.me` | `:3100` | メイン SPA（URL 保存・検索・Ask・後で読む・連携承認） |
| `apps/hazy-note` | `hazy-note` (Static Assets) | `https://note.hz.nknighta.me` | `:3000` | ノート作成・整理・分析・エクスポート SPA |
| `apps/hazy-dash` | `hazy-dash` (Static Assets) | `https://dash.hz.nknighta.me` | `:3200` | ホーム画面ダッシュボード SPA（外部ミラー: `nk4dev/hazy-dash`） |
| `packages/api-client` | `@repo/api-client` | — | — | 型付き API クライアント (`createHazyClient`, `useHazyClient`)・DTO 型・Auth ヘルパー |
| `packages/db` | `@repo/db` | — | — | Drizzle スキーマ・DB クライアント・マイグレーション・FTS トリガー |

### 主要ライブラリ・ランタイム

- **Backend (`apps/api`)**:
  - Runtime: Cloudflare Workers (`nodejs_compat`, `global_fetch_strictly_public`, compat date `2026-08-14`)
  - Web Framework: `hono` (`^4.10.4`) / ローカル実行: `@hono/node-server` (`^1.14.0`) + `tsx`
  - Auth: `better-auth` (`^1.7.30`) — Drizzle adapter (`pg`), GitHub OAuth, `bearer()` plugin, cross-subdomain cookies (`.hz.nknighta.me`)
  - Validation: `zod` (`^4.4.3`)
  - Scraping / Metadata: `cheerio` (`^1.2.0`)（SSRF 対策のため `global_fetch_strictly_public` + `url-safety.ts`）
  - AI / LLM: `openai` (`^7.4.0`) SDK 経由で OpenRouter（任意で Cloudflare AI Gateway 経由）
  - ORM / DB: `drizzle-orm` (`^0.45.2`), `@neondatabase/serverless` (`^1.1.0`), `postgres` (`^3.4.9`)
  - Test / Lint: `vitest` (`^3.2.7`), `@biomejs/biome` (`2.5.9`), `typescript` (`^5`), `wrangler` (`^4.123.0`)

- **Database (`packages/db`)**:
  - Neon Postgres（本番・リモート） / ローカル Postgres（開発時は `localhost`/`127.0.0.1`/`::1` を自動判定して `postgres.js` に切替）
  - `drizzle-orm` (`^0.45.2`), `drizzle-kit` (`^0.31.10`)
  - 全文検索: `tsvector` + GIN インデックス + `before insert or update` トリガー（`packages/db/sql/search-vector-trigger.sql`）

- **Frontend SPAs (`apps/hazy`, `apps/hazy-note`, `apps/hazy-dash`)**:
  - Build: `vite` (`^6.4.x`), `@vitejs/plugin-react` (`^4.7.0`), `tailwindcss` (`^4`) / `@tailwindcss/vite`
  - UI: `react` (`19.2.8`), `@tanstack/react-router` (`^1.131+` / `^1.171`), `@tanstack/react-query` (`^5.101.4`, `hazy` / `hazy-dash`)
  - `hazy`: `shadcn`, `radix-ui`, `lucide-react`, `use-intl` (`en` / `ja`), `sonner`, `date-fns`, `zod`
  - `hazy-note`: `shadcn`, `@base-ui/react`, `quill` (`^2.0.3`), `quilljs-markdown`, `@ternlight/base` (`^0.1.1`, WASM セマンティック検索), `@hugeicons/react`, `@phosphor-icons/web`
  - `hazy-dash`: `lucide-react`, `clsx`, `tailwind-merge`, `vitest`

### AI / OpenRouter 設定

- 接続先: `https://openrouter.ai/api/v1`（`CF_AI_GATEWAY_ACCOUNT_ID` と `CF_AI_GATEWAY_ID` が両方あれば Cloudflare AI Gateway 経由）
- `apps/api/wrangler.jsonc` の本番デフォルトモデル: `meta/muse-ember-1.1:free`
- `apps/api/src/env.ts` のコードデフォルトモデル: `google/gemma-4-26b-a4b-it:free`
- フォールバックモデル: `google/gemini-2.5-flash-lite`, `openai/gpt-4o-mini`
- リトライ: HTTP `429`, `500`, `502`, `503` を 1 回リトライ（タイムアウト 20 秒、遅延 1.2 秒）

### 環境変数（`apps/api`）

すべて起動時は任意扱い（未設定でも起動し、該当機能呼び出し時に `503 service_not_configured` 等を返す）。

| 変数名 | 種別 | 用途 |
|---|---|---|
| `DATABASE_URL` | Secret | Neon / Postgres 接続文字列 |
| `BETTER_AUTH_SECRET` | Secret | Better Auth 署名シークレット（32 byte 以上推奨） |
| `BETTER_AUTH_URL` | Var | Auth ベース URL（本番: `https://api.hz.nknighta.me`） |
| `GITHUB_CLIENT_ID` / `GITHUB_CLIENT_SECRET` | Secret | GitHub OAuth App |
| `COOKIE_DOMAIN` | Var | クロスサブドメイン Cookie ドメイン（本番: `.hz.nknighta.me`） |
| `NEXT_PUBLIC_APP_URL` | Var | メイン SPA の URL（デフォルト: `http://localhost:3100`） |
| `CORS_ALLOWED_ORIGINS` | Var | カンマ区切りの許可 Origin（`localhost:3000/3100/3200` は常時許可） |
| `OPENROUTER_API_KEY` | Secret | OpenRouter API キー（任意） |
| `OPENROUTER_MODEL_ID` | Var | 使用モデル ID |
| `OPENROUTER_SITE_URL` / `OPENROUTER_APP_NAME` | Var | OpenRouter リファラーヘッダー用 |
| `CF_AI_GATEWAY_ACCOUNT_ID` / `CF_AI_GATEWAY_ID` | Var | Cloudflare AI Gateway 経由にする場合（任意） |

---

## 2. 認証・認可・プロファイル・CORS

### 認証方式（`/v1/**`）

`/v1/connect/token` と `/health` を除く全 `/v1/**` エンドポイントは `authMiddleware` で保護される。

1. **Connected App Token (`hz_…`)** — `authVia: "api_token"`
   - ヘッダー: `Authorization: Bearer hz_...`
   - 他プロジェクト / ネイティブアプリ / 外部ダッシュボード向け。
   - **Connect with Hazy**（PKCE S256 Authorization Code フロー）で発行。
   - DB には SHA-256 ハッシュのみ保存（`api_tokens.token_hash`）。
   - 制限: `authVia === "api_token"` の場合、`/v1/connect/*`（トークン発行・一覧・失効）は `403 forbidden`。
2. **Better Auth Session** — `authVia: "better_auth"`
   - ファーストパーティ SPA: クロスサブドメイン Cookie（`credentials: "include"`, ドメイン `.hz.nknighta.me`）。
   - Bearer プラグイン対応: `Authorization: Bearer <session_token>` も利用可能。
   - エンドポイント: `/api/auth/*`（`GET`, `POST`）。GitHub OAuth コールバックは `https://api.hz.nknighta.me/api/auth/callback/github`。

### Connect with Hazy（外部クライアント連携フロー）

1. クライアントが PKCE (`code_verifier`, `code_challenge = base64url(sha256(code_verifier))`, method=`S256`) を生成。
2. ユーザーを `https://hz.nknighta.me/connector/add?client_name=...&redirect_uri=...&code_challenge=...&state=...` へ遷移。
   - `redirect_uri` は `https://`（または `localhost` / `127.0.0.1` / `[::1]` の `http://`）、フラグメント不可。
3. サインイン済みユーザーが承認すると SPA が `POST /v1/connect/authorize` を呼び、1 回限り・有効期限 5 分の `code` を取得して `redirect_uri?code=...&state=...` へリダイレクト。
4. クライアントが `POST /v1/connect/token`（認証不要）へ `{ code, codeVerifier, redirectUri }` を送信し、`{ accessToken: "hz_...", tokenType: "Bearer", clientName }` を取得。
5. 以後のリクエストで `Authorization: Bearer hz_...` を付与。`redirect_uri` の Origin は `api_tokens.client_origin` に記録され、失効されていない限りサードパーティ CORS が許可される（`credentials: false`）。

### マルチプロファイルヘッダー

- 任意ヘッダー: `X-Hazy-Profile-Id: <profile-uuid>`
- 未指定時はユーザーのデフォルトプロファイルに解決される。
- `saved_urls` / `collections` / `ask_threads` はプロファイル単位でスコープされる（多対多の共有リンクテーブルあり）。
- `/v1/note/*` は現状 `user.id` スコープ（`X-Hazy-Profile-Id` は参照しない）。

### CORS 許可ヘッダー / メソッド

- Methods: `GET`, `POST`, `PATCH`, `DELETE`, `OPTIONS`
- Allow Headers: `Content-Type`, `Authorization`, `X-Hazy-Profile-Id`
- Expose Headers: `Content-Disposition`（エクスポート・画像ダウンロード用）

---

## 3. レスポンス形式・エラー形式

### 成功レスポンス

```json
{ "data": <T> }
```

例外（生レスポンスを返すエンドポイント）:
- `GET /health` → `{ "ok": true }`
- `GET /v1/items/:id/image` → 画像バイナリ（`Content-Disposition: attachment`）
- `GET /v1/export/items`, `/v1/export/items/:id`, `/v1/export/collections/:id` → Markdown / JSON テキスト（`Content-Disposition`）
- `GET /v1/note/export/gemini` → Markdown / JSON テキスト（`Content-Disposition`）

### エラーレスポンス

```json
{
  "error": {
    "code": "validation_error",
    "message": "Request validation failed.",
    "details": { ... }
  }
}
```

主なエラーコード:

| HTTP Status | `code` | 説明 |
|---|---|---|
| 400 | `validation_error` | Zod バリデーション失敗・不正な UUID / cursor / パラメータ |
| 400 | `invalid_grant` | Connect PKCE コード無効・期限切れ・`codeVerifier` 不一致 |
| 401 | `unauthorized` | 未認証・無効なトークン |
| 403 | `forbidden` | `hz_…` トークンで `/v1/connect/*` にアクセス |
| 404 | `not_found` | リソースが存在しない（または別ユーザー/別プロファイル所有） |
| 409 | `conflict` | プロファイル名重複・対象プロファイル内に同一 URL 既存 |
| 500 | `internal_error` | 未処理のサーバーエラー |
| 502 | `image_fetch_failed` / `upstream_error` | 外部画像取得失敗・OpenRouter 等のアップストリームエラー |
| 503 | `service_not_configured` | `DATABASE_URL` / Better Auth / OpenRouter 等の未設定 |

---

## 4. データベーススキーマ（`@repo/db`）

### Enums

| Enum 名 | 値 |
|---|---|
| `locale` | `"en"`, `"ja"` |
| `answer_language_mode` | `"interface"`, `"source"` |
| `fetch_status` | `"pending"`, `"success"`, `"error"` |
| `read_later_status` | `"inbox"`, `"snoozed"`, `"read"`, `"archived"` |
| `ask_role` | `"user"`, `"assistant"` |
| `source_kind` | `"article"`, `"pdf"`, `"video"`, `"thread"`, `"note"` |
| `note_status` | `"draft"`, `"done"` |

### テーブル一覧（`packages/db/src/schema.ts`）

#### 認証・ユーザー・設定
- **`users`**: `id` (uuid PK), `clerk_id` (varchar(191) unique, nullable — 互換残存), `email` (varchar(320)), `email_verified` (boolean), `display_name` (varchar(255)), `avatar_url` (text), `created_at`, `updated_at`
- **`session`** (Better Auth): `id` (text PK), `user_id` (FK users cascade), `token` (text unique), `expires_at`, `ip_address`, `user_agent`, `created_at`, `updated_at`
- **`account`** (Better Auth): `id` (text PK), `user_id` (FK users cascade), `account_id`, `provider_id`, `access_token`, `refresh_token`, `access_token_expires_at`, `refresh_token_expires_at`, `scope`, `id_token`, `password`, `created_at`, `updated_at`
- **`verification`** (Better Auth): `id` (text PK), `identifier`, `value`, `expires_at`, `created_at`, `updated_at`
- **`user_preferences`**: `user_id` (uuid PK FK users cascade), `interface_locale` (`locale`, default `"en"`), `answer_language_mode` (`answer_language_mode`, default `"interface"`), `notify_read_later_digest` (boolean default true), `notify_weekly_stats` (boolean default false), `updated_at`
- **`profiles`**: `id` (uuid PK), `user_id` (FK users cascade), `name` (varchar(100)), `created_at`, `updated_at` — unique(`user_id`, `name`)

#### 外部連携（Connect with Hazy）
- **`connect_codes`**: `code_hash` (varchar(64) PK), `user_id` (FK users cascade), `client_name` (varchar(100)), `redirect_uri` (text), `code_challenge` (varchar(128)), `expires_at`, `created_at`
- **`api_tokens`**: `id` (uuid PK), `user_id` (FK users cascade), `token_hash` (varchar(64) unique), `client_name` (varchar(100)), `client_origin` (text), `last_used_at`, `revoked_at`, `created_at`

#### コア（Hazy Read-Later / Library）
- **`saved_urls`**: `id` (uuid PK), `user_id` (FK users), `profile_id` (FK profiles), `url` (text), `normalized_url` (text), `domain` (varchar(255)), `title` (text), `description` (text), `favicon_url` (text), `og_image_url` (text), `summary` (text), `tags` (text[]), `extracted_text` (text), `content_language` (varchar(8)), `estimated_read_minutes` (int), `fetch_status` (`fetch_status`), `fetch_error` (text), `search_vector` (tsvector, GIN), `created_at`, `updated_at`
  - `hazy-note` 拡張カラム: `kind` (`source_kind` default `"article"`), `points` (text[]), `suggested_tags` (text[]), `duration_label` (text), `quote_candidates` (int default 0), `related_note_id` (uuid FK notes set null), `project_id` (uuid FK projects set null), `summary_lines` (text[])
  - 制約/Index: unique(`profile_id`, `normalized_url`), GIN(`search_vector`), GIN(`tags`)
- **`saved_url_profiles`**: `saved_url_id` (FK saved_urls cascade), `profile_id` (FK profiles cascade), `created_at` — unique(`saved_url_id`, `profile_id`)
- **`read_later_state`**: `id` (uuid PK), `user_id` (FK users cascade), `saved_url_id` (FK saved_urls cascade), `status` (`read_later_status` default `"inbox"`), `snoozed_until`, `marked_read_at`, `created_at`, `updated_at` — unique(`user_id`, `saved_url_id`)
- **`collections`**: `id` (uuid PK), `user_id` (FK users cascade), `profile_id` (FK profiles cascade), `name` (varchar(255)), `description` (text), `color` (varchar(32)), `summary` (text), `summary_updated_at`, `tone` (varchar(16) default `"neutral"`, legacy), `created_at`, `updated_at`
- **`collection_profiles`**: `collection_id` (FK collections cascade), `profile_id` (FK profiles cascade), `created_at` — unique(`collection_id`, `profile_id`)
- **`collection_items`**: `id` (uuid PK), `collection_id` (FK collections cascade), `saved_url_id` (FK saved_urls cascade), `created_at` — unique(`collection_id`, `saved_url_id`)

#### Ask（AI 質問応答）
- **`ask_threads`**: `id` (uuid PK), `user_id` (FK users cascade), `profile_id` (FK profiles cascade), `title` (text), `created_at`, `updated_at`
- **`ask_thread_profiles`**: `ask_thread_id` (FK ask_threads cascade), `profile_id` (FK profiles cascade), `created_at` — unique(`ask_thread_id`, `profile_id`)
- **`ask_messages`**: `id` (uuid PK), `thread_id` (FK ask_threads cascade), `role` (`ask_role`), `content` (text), `model_id` (varchar(255)), `used_fallback` (boolean default false), `created_at`
- **`ask_message_citations`**: `id` (uuid PK), `message_id` (FK ask_messages cascade), `saved_url_id` (FK saved_urls cascade), `rank` (int), `snippet` (text)

#### Hazy Note ドメイン
- **`projects`**: `id` (uuid PK), `user_id` (FK users cascade), `name` (text), `description` (text), `tone` (varchar(16) default `"neutral"`), `created_at`, `updated_at`
- **`notes`**: `id` (uuid PK), `user_id` (FK users cascade), `collection_id` (FK collections set null, deprecated), `project_id` (FK projects set null), `title` (text), `status` (`note_status` default `"draft"`), `tags` (jsonb `{ label, tone }[]`), `blocks` (jsonb legacy), `body` (jsonb Quill `DeltaOp[]`), `suggestions` (jsonb `{ id, kind, text, ref? }[]`), `sources` (jsonb `{ n, label, cited, url? }[]`), `links` (jsonb `{ noteId, title, reason }[]`), `flags` (jsonb `{ icon, tone, text }[]`), `created_at`, `updated_at`
- **`compare_boards`**: `id` (uuid PK), `user_id`, `collection_id` (deprecated), `project_id`, `sources` (text[]), `axes` (jsonb `{ name, values, accentCols }[]`), `summary` (text), `candidate_axes` (text[]), `updated_at`
- **`insight_profiles`**: `id` (uuid PK), `user_id`, `project_id` (nullable = アカウント全体), `stats` (jsonb), `profile` (text), `themes` (jsonb `{ label, weight, note }[]`), `leanings` (jsonb string[]), `blind_spots` (jsonb string[]), `next_steps` (jsonb string[]), `llm` (boolean), `created_at`, `updated_at`
- **`graph_snapshots`**: `user_id` (uuid PK FK users cascade), `nodes` (jsonb), `edges` (jsonb), `isolated` (jsonb string[]), `updated_at`

### 全文検索トリガー（`saved_urls.search_vector`）

`to_tsvector('simple', ...)` の重み付け（`packages/db/sql/search-vector-trigger.sql`）:
- Weight `A`: `title`, `tags`
- Weight `B`: `description`, `summary`
- Weight `C`: `extracted_text`

スキーマ適用後に `pnpm --filter @repo/db db:trigger` で反映。

---

## 5. API エンドポイント一覧

ベース URL（本番）: `https://api.hz.nknighta.me`（開発: `http://localhost:8787`）

### Public / Auth
| Method | Path | 説明 |
|---|---|---|
| `GET` | `/health` | ヘルスチェック → `{ ok: true }` |
| `GET`/`POST` | `/api/auth/*` | Better Auth ハンドラ（GitHub SSO・セッション確認・サインアウト等） |
| `POST` | `/v1/connect/token` | PKCE 認可コード交換（body: `{ code, codeVerifier, redirectUri }`）→ `ConnectTokenDTO` |

### Items (`/v1/items`)
| Method | Path | 入力 | 応答 (`data`) |
|---|---|---|---|
| `GET` | `/v1/items` | query: `cursor?` (uuid), `limit?` (1–100, default 30), `sort?` (`newest`/`oldest`) | `PaginatedResponse<SavedUrlDTO>` |
| `POST` | `/v1/items` | `{ url }`（既存なら `200`、新規ならメタデータ取得して `201`） | `SavedUrlDTO` |
| `GET` | `/v1/items/:id` | — | `SavedUrlDTO` |
| `PATCH` | `/v1/items/:id` | `{ title?, domain?, summary?, ogImageUrl?, tags? }` | `SavedUrlDTO` |
| `PATCH` | `/v1/items/:id/profiles` | `{ profileIds: uuid[] }` (1 件以上) | `EntityProfilesDTO` |
| `DELETE` | `/v1/items/:id` | — | `{ id }` |
| `POST` | `/v1/items/:id/refetch` | — | `SavedUrlDTO` |
| `POST` | `/v1/items/:id/summarize` | — | `SavedUrlDTO` |
| `GET` | `/v1/items/:id/image` | —（X/Twitter は `fxtwitter.com` フォールバックあり） | 画像バイナリ（生レスポンス） |

### Collections (`/v1/collections`)
| Method | Path | 入力 | 応答 (`data`) |
|---|---|---|---|
| `GET` | `/v1/collections` | — | `{ items: CollectionDTO[] }` |
| `POST` | `/v1/collections` | `{ name, description?, color? }` | `CollectionDTO` (`201`) |
| `GET` | `/v1/collections/:id` | — | `CollectionDetailDTO` |
| `PATCH` | `/v1/collections/:id` | `{ name?, description?, color? }` | `CollectionDTO` |
| `PATCH` | `/v1/collections/:id/profiles` | `{ profileIds: uuid[] }` | `EntityProfilesDTO` |
| `DELETE` | `/v1/collections/:id` | — | `{ id }` |
| `POST` | `/v1/collections/:id/items` | `{ savedUrlId }` | `CollectionItemRefDTO` (`201`) |
| `DELETE` | `/v1/collections/:id/items/:savedUrlId` | — | `CollectionItemRefDTO` |
| `POST` | `/v1/collections/:id/summarize` | `{ locale?: "en" \| "ja" }` | `CollectionSummaryDTO` |

### Ask (`/v1/ask`)
| Method | Path | 入力 | 応答 (`data`) |
|---|---|---|---|
| `POST` | `/v1/ask` | `{ question, answerLanguageOverride?, collectionIds? (<=5) }` | `AskResponseDTO` (`201`) |
| `GET` | `/v1/ask/threads` | —（最新 50 件） | `AskThreadListDTO` |
| `GET` | `/v1/ask/threads/:id` | — | `AskThreadDetailDTO` |
| `PATCH` | `/v1/ask/threads/:id/profiles` | `{ profileIds: uuid[] }` | `EntityProfilesDTO` |
| `DELETE` | `/v1/ask/threads/:id` | — | `{ id }` |
| `POST` | `/v1/ask/threads/:id/messages` | `{ question, answerLanguageOverride?, collectionIds? (<=5) }` | `AskResponseDTO` (`201`) |

### Read Later / Search / Me / Profiles / Export / Connect
| Method | Path | 入力 | 応答 (`data`) |
|---|---|---|---|
| `GET` | `/v1/read-later` | — | `ReadLaterQueueDTO` |
| `GET` | `/v1/read-later/stats` | — | `ReadLaterStatsDTO` |
| `PATCH` | `/v1/read-later/:itemId` | `{ status, snoozedUntil? (ISO datetime) }` | `ReadLaterStateDTO` |
| `GET` | `/v1/search` | query: `q` (必須), `limit?` (1–50, default 20) | `SearchResponseDTO` |
| `GET` | `/v1/me` | — | `MeDTO` |
| `PATCH` | `/v1/me` | `Partial<UserPreferencesDTO>` | `UserPreferencesDTO` |
| `GET` | `/v1/profiles` | — | `{ profiles: ProfileDTO[] }` |
| `POST` | `/v1/profiles` | `{ name }` | `{ profile: ProfileDTO }` (`201`) |
| `PATCH` | `/v1/profiles/:id` | `{ name }` | `{ profile: ProfileDTO }` |
| `DELETE` | `/v1/profiles/:id` | —（最後の 1 件は削除不可） | `{ ok: true }` |
| `GET` | `/v1/export/items` | query: `ids` (必須, comma区切り, 1–100件), `format?` (`md`/`json`), `includeContent?`, `includeNotes?` | Markdown / JSON（生レスポンス） |
| `GET` | `/v1/export/items/:id` | query: `format?`, `includeContent?`, `includeNotes?` | Markdown / JSON（生レスポンス） |
| `GET` | `/v1/export/collections/:id` | query: `format?`, `includeContent?`, `includeNotes?` | Markdown / JSON（生レスポンス） |
| `POST` | `/v1/connect/authorize` | `{ clientName, redirectUri, codeChallenge, codeChallengeMethod: "S256" }` (first-party session 必須) | `ConnectCodeDTO` (`201`) |
| `GET` | `/v1/connect/apps` | — (first-party session 必須) | `{ items: ConnectedAppDTO[] }` |
| `DELETE` | `/v1/connect/apps/:id` | — (first-party session 必須) | `{ id }` |

### Hazy Note (`/v1/note`)
| Method | Path | 入力 | 応答 (`data`) |
|---|---|---|---|
| `GET` | `/v1/note/items` | — | `NoteItemDTO[]` |
| `GET` | `/v1/note/items/importable` | — | `NoteItemDTO[]` |
| `POST` | `/v1/note/items` | `{ url }` または `{ text }` (メモ追加) | `NoteItemDTO` (`201`) |
| `GET` | `/v1/note/items/:id` | — | `NoteItemDTO` |
| `PATCH` | `/v1/note/items/:id` | `{ title?, tags?, projectId?, summary?, points? }` | `NoteItemDTO` |
| `DELETE` | `/v1/note/items/:id` | — | `{ ok: true }` |
| `POST` | `/v1/note/items/:id/read` | — | `NoteItemDTO` |
| `GET` | `/v1/note/projects` | — | `NoteProjectDTO[]` |
| `POST` | `/v1/note/projects` | `{ name, description?, tone? }` | `NoteProjectDTO` (`201`) |
| `GET` | `/v1/note/projects/:id` | — | `NoteProjectDetailDTO` |
| `PATCH` | `/v1/note/projects/:id` | `{ name?, description?, tone? }` | `NoteProjectDTO` |
| `DELETE` | `/v1/note/projects/:id` | — | `{ ok: true }` |
| `GET` | `/v1/note/notes` | — | `NoteDTO[]` |
| `POST` | `/v1/note/notes` | `{ title?, projectId?, text?, body?, suggestions?, tags?, status?, sources? }` | `NoteDTO` (`201`) |
| `GET` | `/v1/note/notes/:id` | — | `NoteDTO` |
| `PATCH` | `/v1/note/notes/:id` | `{ text }` のみなら段落追記、それ以外は部分更新 | `NoteDTO` |
| `DELETE` | `/v1/note/notes/:id` | — | `{ ok: true }` |
| `POST` | `/v1/note/notes/:id/suggestion` | `{ id, action: "accept" \| "dismiss" }` | `NoteDTO` |
| `GET` | `/v1/note/tags` | — | `NoteTagDTO[]` |
| `GET` | `/v1/note/analyze` | query: `project?` | `NoteInsightProfileDTO` |
| `POST` | `/v1/note/analyze` | `{ projectId? }` | `NoteInsightProfileDTO` |
| `POST` | `/v1/note/search/chat` | `{ query, history? (<=6) }` | `NoteSearchChatAnswerDTO` |
| `GET` | `/v1/note/export` | query: `noteId`, `format?` (`blog`/`memo`/`bullets`) | `NoteExportDraftDTO` |
| `POST` | `/v1/note/export` | `{ noteId, format? }` | `NoteExportDraftDTO & { exportedTo }` |
| `GET` | `/v1/note/export/gemini` | query: `kind` (`item`/`project`), `id` (uuid), `format?` (`md`/`json`), `includeContent?` | Markdown / JSON（生レスポンス） |

---

## 6. 主要 Wire DTO（`packages/api-client/src/types.ts`）

```ts
type SavedUrlDTO = {
  id: string;
  url: string;
  domain: string | null;
  title: string | null;
  description: string | null;
  faviconUrl: string | null;
  ogImageUrl: string | null;
  summary: string | null;
  tags: string[];
  contentLanguage: string | null;
  estimatedReadMinutes: number | null;
  fetchStatus: "pending" | "success" | "error";
  fetchError: string | null;
  createdAt: string;
  updatedAt: string;
  readLaterStatus: "inbox" | "snoozed" | "read" | "archived" | null;
  profileIds: string[];
};

type PaginatedResponse<T> = { items: T[]; nextCursor: string | null };

type CollectionDTO = {
  id: string;
  name: string;
  description: string | null;
  color: string | null;
  summary: string | null;
  summaryUpdatedAt: string | null;
  itemCount: number;
  previewImages: string[];
  createdAt: string;
  profileIds: string[];
};

type AskCitationDTO = {
  savedUrlId: string;
  title: string | null;
  domain: string | null;
  url: string;
  faviconUrl: string | null;
  snippet: string;
  rank: number;
};

type AskMessageDTO = {
  id: string;
  role: "user" | "assistant";
  content: string;
  modelId: string | null;
  usedFallback: boolean;
  createdAt: string;
  citations?: AskCitationDTO[];
};

type MeDTO = {
  id: string;
  email: string | null;
  displayName: string | null;
  avatarUrl: string | null;
  preferences: {
    interfaceLocale: "en" | "ja";
    answerLanguageMode: "interface" | "source";
    notifyReadLaterDigest: boolean;
    notifyWeeklyStats: boolean;
  };
};

type NoteDeltaOp = {
  insert?: string | Record<string, unknown>;
  delete?: number;
  retain?: number | Record<string, unknown>;
  attributes?: Record<string, unknown>;
};
```

---

## 7. 他プロジェクトからの利用例

### TypeScript（モノレポ内: `@repo/api-client`）

```ts
import { createHazyClient } from "@repo/api-client";

const client = createHazyClient({
  baseUrl: "https://api.hz.nknighta.me",
  // Better Auth Cookie を使う場合（ファーストパーティ SPA）:
  credentials: "include",
  // または Connect with Hazy の hz_… トークンを使う場合:
  getToken: async () => process.env.HAZY_TOKEN ?? null,
  getProfileId: () => activeProfileId, // 任意
});

const { items, nextCursor } = await client.items.list({ limit: 20, sort: "newest" });
const saved = await client.items.save("https://example.com/article");
const answer = await client.ask.ask({ question: "React 19 の変更点は？" });
```

### curl（外部プロジェクト）

```bash
# 保存済み URL 一覧
curl -H "Authorization: Bearer hz_YOUR_TOKEN" \
  "https://api.hz.nknighta.me/v1/items?limit=10"

# キーワード検索
curl -H "Authorization: Bearer hz_YOUR_TOKEN" \
  "https://api.hz.nknighta.me/v1/search?q=cloudflare&limit=5"

# URL を保存
curl -X POST \
  -H "Authorization: Bearer hz_YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"url":"https://example.com"}' \
  "https://api.hz.nknighta.me/v1/items"
```

---

## 8. 関連ドキュメント

- セットアップ / デプロイ手順: `docs/ai/setup.md`
- モノレポ規約: `CLAUDE.md`
- Flutter 向け API 詳細仕様: `docs/ai/flutter/README.md`
