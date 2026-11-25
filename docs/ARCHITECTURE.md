# Architecture

How AniWatch is put together: the software it uses, what runs where, and how a
video gets from a source to the viewer's screen.

## Overview

```
                         ┌──────────────────────────────┐
                         │   Viewer's browser           │
                         │   Next.js pages + React      │
                         │   hls.js video player        │
                         └──┬─────────┬──────────┬──────┘
          anime info        │         │ streams  │ accounts, My List,
          (lists, search)   │         │ & video  │ Kuhi's address
                            ▼         ▼          ▼
 ┌─────────────────────┐  ┌──────────────────┐  ┌─────────────────────┐
 │ Vercel              │  │ Cloudflare quick │  │ Supabase            │
 │ Next.js server      │  │ tunnel           │  │ Auth (Google/email) │
 │ (renders pages)     │  │ https://…trycf…  │  │ Postgres: library,  │
 └──┬──────────────┬───┘  └────────┬─────────┘  │ app_config          │
    ▼              ▼               ▼            └──────────▲──────────┘
 ┌────────┐  ┌──────────┐  ┌──────────────────┐            │
 │AniList │  │ Jikan    │  │ Kuhi API (Python)│            │ publishes the
 │GraphQL │  │(MAL data)│  │ on the Kuhi host │────────────┘ tunnel address
 └────────┘  └──────────┘  └────────┬─────────┘   (publish-tunnel-url.ps1)
                                    ▼
                           ┌──────────────────┐
                           │ Anikoto / video  │
                           │ hosts (third     │
                           │ party)           │
                           └──────────────────┘
```

Three pieces run separately:

| Piece | Where it runs | What it does |
|---|---|---|
| **Website** (this repo) | Vercel | Pages, search, the player, accounts UI |
| **Kuhi API** | The Kuhi host: currently the owner's Windows PC | Finds an episode's streams and subtitles; proxies video so the hosts accept it |
| **Supabase** | Supabase cloud | Sign-in, each user's list and progress, Kuhi's current address |

## Software used

### Website

| Software | Version | Role |
|---|---|---|
| Next.js (App Router) | 16.2.7 | Framework: server-rendered pages, routing. `proxy.ts` (Next 16's replacement for middleware) keeps the login session fresh |
| React | 19.2 | UI |
| TypeScript | 5 | Language |
| Tailwind CSS | 4 | Styling |
| hls.js | 1.5 | Plays HLS (`.m3u8`) video in the browser |
| @supabase/ssr, supabase-js | 0.10 / 2.10x | Sign-in and database from the browser and server |
| @tanstack/react-query | 5 | Client-side data fetching |
| lucide-react | 1.x | Icons |

### Kuhi host

| Software | Role |
|---|---|
| [Kuhi Anime API](https://github.com/aryaniiil/kuhi-anime-api) (Python 3.11, FastAPI, Uvicorn, httpx) by aryaniiil | Stream lookup and video proxy |
| cloudflared (Cloudflare quick tunnel) | Gives Kuhi a public HTTPS address without opening ports |
| `kuhi-host/*.bat`, `publish-tunnel-url.ps1` (this repo) | Start/stop everything; publish the tunnel address to Supabase |

### Data sources

| Source | Used for |
|---|---|
| AniList GraphQL API | Browsing, search, posters; maps MAL ids to AniList ids (Kuhi looks streams up by AniList id) |
| Jikan (unofficial MyAnimeList API) | Anime details and episode lists; pages are keyed by MAL id |
| Anikoto, via Kuhi | The video streams and English subtitle files |

## Code layout

```
src/
  app/                      pages (Next.js App Router)
    page.tsx                home
    search/ genre/ type/ popular/ added/ updates/   browsing
    watch/[animeId]/[ep]/   watch page (animeId = MAL id)
    library/                My List (client page)
    auth/callback/          finishes Google / email sign-in
    auth/reset-password/    set a new password
  components/
    KuhiPlayer.tsx          the player: sub/dub, servers, subtitles, resume
    LibraryButtons.tsx      Add to watchlist / Favorite
    AuthButton.tsx, AuthModal.tsx, Navbar.tsx, ...
  lib/
    api/anilist.ts          AniList queries
    api/jikan.ts            Jikan queries
    api/kuhi.ts             Kuhi URLs + runtime lookup of Kuhi's address
    library.ts              progress (browser + Supabase), watchlist, favorites
    supabase/               browser/server clients, session refresh
proxy.ts                    runs on every request: refreshes the Supabase session
supabase/migrations/        database tables and policies
kuhi-host/                  scripts that run Kuhi + tunnel on the Kuhi host
```

## How playing an episode works

1. The watch page (server) gets the anime from AniList/Jikan, including its
   **AniList id**, and renders `KuhiPlayer`.
2. The player looks up **Kuhi's address** (see below), then asks Kuhi:
   `GET /anime/extract/{anilistId}?e={episode}&type=sub&provider=anikoto`.
   Kuhi answers with HLS streams (several servers), a backup embed player, and
   subtitle files.
3. In parallel it loads hls.js and the saved progress, so none of them wait on
   each other.
4. hls.js plays the stream **through Kuhi's proxy** (`/proxy_m3u8`,
   `/proxy_segment`), which adds the `Referer` the video hosts require. The
   server that worked last time is tried first; a server that buffers nothing
   in 15 s is skipped. If every server fails, the embed player is used.
5. Subtitles (`.vtt`) are fetched through the same proxy, turned into a
   `text/vtt` blob, and attached as `<track>`s (English on by default).
6. After sub starts, the player checks for a dub in the background, so the Dub
   tab can show *available* or *not available*.
7. Kuhi's answers are cached in `sessionStorage` for 10 minutes, and the next
   episode is looked up at 85% of the current one, so going back or
   continuing is instant.

## Finding Kuhi: the tunnel address

A Cloudflare quick tunnel gets a **new random address every time it starts**.
`NEXT_PUBLIC_*` values are fixed into the site when it's built, so storing the
address in a Vercel variable would mean a redeploy after every restart. Instead:

1. `publish-tunnel-url.ps1` (on the Kuhi host) reads the tunnel's current
   address from cloudflared's local metrics endpoint
   (`127.0.0.1:20241/quicktunnel`) every 30 s.
2. When the address changes, it calls the Supabase function
   `set_kuhi_url(secret, url)`. The function checks the secret against a
   SHA-256 hash stored in the database, so nobody else can redirect the site.
3. The player reads `app_config.kuhi_api_url` (readable by anyone) once per
   page, caches it for 2 minutes, and forgets it if Kuhi stops answering.
   `NEXT_PUBLIC_KUHI_API_URL` is only the fallback. On `localhost` the site
   uses the local Kuhi directly.

## Accounts and My List

- **Sign-in:** Supabase Auth with Google OAuth or email and password.
  `/auth/callback` exchanges the code for a session and returns to the page the
  user came from. `proxy.ts` refreshes the session cookie on each request using
  `getClaims()` (checked locally, no network call).
- **`library` table:** one row per user per anime: `in_watchlist`, `favorite`,
  `last_episode`, `position_seconds`, `duration_seconds`, `updated_at`. Row Level
  Security lets each user read and change only their own rows.
- **Progress:** saved to `localStorage` every 5 s (works signed out; last 60
  shows), and to Supabase every 30 s and on pause/close when signed in. On
  play, the newer of the two is used as the resume point. Nothing here is
  awaited before the video starts.

## Hosting Kuhi

Kuhi currently runs on the owner's PC, so the live site only plays video while
that PC is on and `start-kuhi.bat` is running.

The intended permanent home is an **Oracle Cloud Always Free** server (Ampere
A1 ARM, or the AMD E2.1.Micro). Kuhi needs little memory (FastAPI + httpx),
and the free tier's 10 TB/month of traffic suits proxying video. The free
servers in the Singapore region are often out of capacity, so creating one may
need repeated attempts. Once a server exists: install Python and Kuhi, run it as
a service, and run cloudflared there (a named tunnel with your own domain gives
a fixed address; with a quick tunnel, the publisher script works the same way).

## Known limitations

- Video only plays while the Kuhi host is running.
- A missing dub takes 20–40 s to be reported, because Kuhi tries every source first.
- Streams come from third-party sites and can break or change without notice.
