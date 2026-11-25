# AniWatch (anistream)

An anime streaming website. Browse and search anime, watch episodes with English
subtitles in sub or dub, and keep a personal list: watchlist, favorites and
"continue watching" that remembers where you stopped.

- **Live site:** https://anistream-nu7u.vercel.app
- **Architecture and software used:** [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

> **Disclaimer.** This is a personal, educational project. It does not host any
> video. Streams are looked up at viewing time from third-party sources through
> the open-source Kuhi API (see [Credits](#credits)). All anime titles, artwork and
> videos belong to their respective copyright owners.

---

## Features

| Area | What it does |
|---|---|
| Browse | Home page with trending and seasonal anime, genres, types (TV, movie, OVA…), popular, recently added and latest updates |
| Search | Instant search by title |
| Watch | HLS video player with server fallback; English subtitles on raw (unsubtitled) videos; separate **Sub** and **Dub** (Dub shows "not available" when there is none) |
| Resume | Picks up where you stopped, on this device and, when signed in, on any device |
| Accounts | Sign in with Google or with email and password (sign-up, email verification, password reset) |
| My List | Continue watching, Watchlist and Favorites at `/library` |
| Speed | Stream lookups are cached in the browser, the next episode is looked up in advance, the last working server is tried first |

---

## How to use the site

1. **Find an anime:** use the search bar, or the Genres / Types / Popular menus.
2. **Watch:** open an anime and pick an episode. Sub plays by default.
   - Click **Dub** to switch audio. If there is no dub for that episode it says
     *Dub · not available*. Your choice is remembered for the next episodes.
   - Subtitles are on by default. Use the video's **CC** button to turn them off.
   - If the main player can't play, a backup player loads automatically.
3. **Save it:** under the episode list, click **Add to watchlist** or the
   **heart** (Favorite). You need to be logged in for this.
4. **Come back later:** open **My List** in the top bar (or click your name/avatar).
   *Continue watching* shows each show with your episode and time. Finished
   episodes continue with the next one.
5. **Log in:** **Login** (top right) → *Continue with Google*, or use email and
   password. Without logging in, your progress is still remembered in this browser.

---

## Running it yourself

You need three things running: the **website** (this repo), the **Kuhi API**
(finds the video streams) and, for the live site, a **tunnel** that makes your
Kuhi reachable from the internet.

### 1. Requirements

- Node.js 20+ and npm
- Python 3.11 (for Kuhi)
- A free [Supabase](https://supabase.com) project (accounts and My List)
- [cloudflared](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/) (only for the live site)

### 2. Kuhi API

```bash
git clone https://github.com/aryaniiil/kuhi-anime-api
cd kuhi-anime-api
pip install -r requirements.txt
py -3.11 -m uvicorn api:app --port 8000
```

### 3. Database (Supabase)

In the Supabase dashboard → **SQL Editor**, run each file in
[`supabase/migrations`](supabase/migrations) in order:

| File | Creates |
|---|---|
| `20261115000000_library.sql` | `library` table: watchlist, favorites, progress (each user sees only their own rows) |
| `20261115010000_kuhi_url.sql` | `app_config` table and `set_kuhi_url` function: where the site finds Kuhi's current address |

For sign-in, in Supabase → **Authentication**:
- **Providers → Google:** turn on, paste the Google OAuth Client ID and Secret.
- **URL Configuration:** Site URL = your site; Redirect URLs = `https://<your-site>/**` and `http://localhost:3000/**`.

### 4. The website

Copy `.env.local.example` to `.env.local` and fill it in:

```bash
NEXT_PUBLIC_SUPABASE_URL=https://<project>.supabase.co
NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=sb_publishable_...   # or NEXT_PUBLIC_SUPABASE_ANON_KEY
NEXT_PUBLIC_KUHI_API_URL=http://127.0.0.1:8000
```

```bash
npm install
npm run dev
```

Open http://localhost:3000. Locally the site talks to Kuhi at `127.0.0.1:8000` directly.

### 5. Making the live site work (Kuhi on your PC)

The live site on Vercel can't reach `127.0.0.1` on your PC, so a free Cloudflare
**quick tunnel** gives Kuhi a public `https://….trycloudflare.com` address. That
address changes every time the tunnel restarts, so a small script publishes the
current one to Supabase, and the site reads it from there. No redeploy needed.

The scripts are in [`kuhi-host/`](kuhi-host). Copy them into your Kuhi folder,
then:

1. Create `tunnel-secret.txt` next to them containing the secret whose SHA-256
   hash is in `20261115010000_kuhi_url.sql` (to use your own secret, put its
   hash in that file before running it).
2. Check the path to the site's `.env.local` at the top of `publish-tunnel-url.ps1`.
3. Double-click **`start-kuhi.bat`**. It starts, in minimized windows:
   - the Kuhi API,
   - the Cloudflare tunnel,
   - the address publisher (checks every 30 s; logs to `logs\publisher.log`,
     where you'll see *"site now uses https://…"*).
4. **`stop-kuhi.bat`** stops all three.
5. To start it with Windows: `Win+R` → `shell:startup` → put a shortcut to
   `start-kuhi.bat` there.

The live site only plays video while this PC is on and Kuhi is running.
Moving Kuhi to an always-on server (e.g. Oracle Cloud's free tier) removes that;
see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#hosting-kuhi).

### 6. Deploying the website

The site is deployed on [Vercel](https://vercel.com) from the `main` branch: every
push redeploys. In Vercel → Settings → Environment Variables set the same
`NEXT_PUBLIC_SUPABASE_*` values. `NEXT_PUBLIC_KUHI_API_URL` there is only a
fallback for when the address can't be read from Supabase.

---

## Troubleshooting

| Problem | Cause and fix |
|---|---|
| "No stream found" / video never loads on the live site | Kuhi or the tunnel isn't running. Run `start-kuhi.bat`; within ~30 s `logs\publisher.log` shows the new address. |
| Kuhi window open but nothing loads | A click inside a console window pauses it. The scripts log to files to avoid this; restart with `stop-kuhi.bat` then `start-kuhi.bat`. |
| "Add to watchlist" does nothing | Not logged in, or the SQL in step 3 wasn't run. |
| Dub takes a while to say "not available" | Kuhi checks every source before giving up (20–40 s). Sub plays meanwhile. |
| Google sign-in returns with "Sign-in failed" | Check the Redirect URLs in Supabase → Authentication → URL Configuration. |

---

## Credits

This project is built on the work of others. Thank you to:

| Project / service | Owner | Used for | License / terms |
|---|---|---|---|
| [**Kuhi Anime API**](https://github.com/aryaniiil/kuhi-anime-api) | **aryaniiil** | Finding episode streams and subtitles, and proxying video | MIT, © 2026 aryaniiil |
| Anikoto (via Kuhi) | its operators | The video source Kuhi is set to use | Third-party site; content belongs to its owners |
| [AniList](https://anilist.co) GraphQL API | AniList | Anime lists, search, posters and ID mapping | [AniList API terms](https://docs.anilist.co) |
| [Jikan](https://jikan.moe) | Jikan team (unofficial MyAnimeList API) | Anime details and episode lists | Data from [MyAnimeList](https://myanimelist.net) |
| [Next.js](https://nextjs.org) | Vercel | Website framework | MIT |
| [React](https://react.dev) | Meta | UI library | MIT |
| [hls.js](https://github.com/video-dev/hls.js) | video-dev | HLS video playback in the browser | Apache-2.0 |
| [Supabase](https://supabase.com) | Supabase | Accounts (Google and email) and database | Apache-2.0 (client libraries) |
| [Tailwind CSS](https://tailwindcss.com) | Tailwind Labs | Styling | MIT |
| [Lucide](https://lucide.dev) | Lucide contributors | Icons | ISC |
| [TanStack Query](https://tanstack.com/query) | TanStack | Data fetching | MIT |
| [Cloudflare Tunnel](https://www.cloudflare.com/products/tunnel/) | Cloudflare | Public address for Kuhi | Cloudflare terms |
| [Vercel](https://vercel.com) | Vercel | Hosting the website | Vercel terms |

Anime metadata and artwork belong to their respective owners and are shown via
AniList and MyAnimeList/Jikan. Please respect their rate limits and terms.
