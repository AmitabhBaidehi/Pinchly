# Pinchly

**Pinch the good stuff.**  
A local-first, BYOK (Bring Your Own Key) **Flutter Android app & Next.js Web/PWA** that turns shared URLs, YouTube videos, social media posts, and web articles into structured, searchable, offline-ready knowledge notes using on-device OCR and AI (Google Gemini & Groq).

---

## What Pinchly Solves

Useful recipes, travel guides, tutorials, and tool lists get buried in browser tabs, chat threads, and social media "Saved" folders as raw links. They are hard to search, lack structure, and disappear if a post is deleted or locked behind a login wall.

Pinchly turns that clutter into a clean, searchable library in 3 steps:
1. **Capture** — Paste any URL (with smart clipboard paste) or share straight from **Android Share Sheet** / **iPhone iOS 26 Share Sheet Shortcut**.
2. **Extract & Enrich** — Pulls article text, metadata, YouTube transcripts, real source hyperlinks, and (on Android) **zero-click on-device ML Kit thumbnail OCR**. Supports **Official Meta oEmbed** for Instagram & Facebook.
3. **Structure, Sync & Export** — Routes content through **Groq** (`<= 10,000` chars) or **Gemini** (`> 10,000` chars) with **zero-hardcode self-healing model selection** (auto-discovers latest available models and recovers on `404` deprecations). Preserves **exact verbatim prompts, commands, code snippets, and relevant video/on-screen details**, automatically **searches and live-verifies official GitHub repo / tool / API links**, syncs across devices via **Supabase RLS**, and exports cleanly to:
   - **Notion** (native rich-text blocks, **code blocks for prompts**, clickable **Tools, Repos & Links**, cover image, emoji icon, auto-properties, and category-specific 2-column templates — zero raw Markdown characters).
   - **Google NotebookLM** (single or bulk clean `.md` downloads, including prompts and resource links).
   - **Microsoft OneNote / Google Docs** (rich HTML + plain-text clipboard copy with iOS/desktop fallbacks).

---

## Why It Is Built This Way

Pinchly is an independent **bootstrap project** built with one simple goal: **give users a real, private, full-featured product without making them pay a subscription** — no SaaS paywall, no paid servers, no MacBook, and no \$99/year Apple Developer account needed to use it on an iPhone.

Because everything runs on **free tiers** (Supabase, Vercel, Cloudflare Turnstile, Google AI Studio, and Groq) and your **own API keys**, there is a short **one-time setup** to get your own private instance running. Once set up, it works seamlessly across desktop and mobile for **\$0/month**.

---

## Key Features (Web / PWA — `web/`)

- **Dual-Theme Design** — **Hyper Dark** (`#0B0D12`) & **Soft Light** (`#F6F7FB`) built with pure CSS Modules & custom properties (no bloated UI framework).
- **Responsive Navigation** — Sticky top navigation bar on desktop (`>= 768px`) with search, theme toggle, profile & logout; clean bottom tab bar on mobile (`< 768px`).
- **Bento Collections & Cover Thumbnails** — Category cards with count badges and real cover thumbnails across Home, Library (1/2/3-col responsive grid with action menus), and Note Reader (hero scrim, 2-col metadata grid, Next Step callout).
- **Security & Bot Protection** —
  - Split-screen Login / Sign-Up / Forgot Password UI.
  - Optional **Google OAuth** login via Supabase.
  - **Authenticator App 2FA (TOTP)** with QR enrollment and **6-digit auto-submit**.
  - **Cloudflare Turnstile** bot protection (Managed / Invisible, theme-aware).
  - Generic login error messages (prevents email enumeration), password strength feedback, and rate-limit cooldown UI.
  - Strict **Row Level Security (`auth.uid() = user_id`)** on `notes`, `source_contents`, and `user_settings` (zero `anon` access).
  - JWT-authenticated API routes (`/api/extract`, `/api/generate`, `/api/models`, `/api/export/notion`), SSRF private-IP blocking, 2 MB response caps, and HTTP security headers (`nosniff`, `DENY`, `HSTS`).
- **Cross-Device Synced Settings** — Add your Gemini, Groq, Notion, and Meta tokens once inside **Settings → Advanced / AI Routing**; they sync privately to every device you sign into.
- **Verbatim Prompts & Relevant Details** — Captures exact AI prompts, system prompts, CLI commands, templates, and concrete on-screen/transcript details instead of generic summaries, with **one-click Copy** in the Note Reader and native **code blocks** in Notion.
- **Auto Link Discovery (GitHub & Web)** — Finds and live-verifies official URLs for every GitHub repo, app, tool, API, or website mentioned in a video or article — even when the original caption has no link.
- **₹0 GitHub Actions Reel Video Worker (Optional)** — One-click **Deep Extract Video** button on Facebook & Instagram Reel notes to extract speech + on-screen text/prompts via an on-demand GitHub Action (zero hosting, zero sleep).

---

## Web / PWA Setup Guide (Step-by-Step, \$0 Cost)

> **Security Notice:** Never commit `.env.local`, `service_role` keys, or personal API tokens to a public repository. All examples below use placeholders.

### 1. Fork or Clone the Repository

```bash
git clone https://github.com/<YOUR_USERNAME>/Pinchly.git
cd Pinchly/web
npm install
```

### 2. Set Up Free Supabase Backend (Database + Auth)

1. Create a free project at [supabase.com](https://supabase.com/).
2. Open **SQL Editor → New query** and run these three schema files in order:
   - `web/supabase/schema.sql`
   - `web/supabase/schema_v2_auth_mfa.sql`
   - `web/supabase/schema_v3_user_settings.sql`
3. Go to **Project Settings → API Keys** and copy:
   - **Project URL** (`https://<YOUR_PROJECT>.supabase.co`)
   - **Publishable / Anon Key** *(never use `service_role` / secret keys on the client!)*

### 3. Configure Environment Variables

Copy `web/.env.example` to `web/.env.local` (already git-ignored):

```env
NEXT_PUBLIC_SUPABASE_URL=https://<YOUR_PROJECT>.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=<YOUR_PUBLISHABLE_OR_ANON_KEY>

# Optional: Cloudflare Turnstile bot protection on /login
NEXT_PUBLIC_TURNSTILE_SITE_KEY=<YOUR_TURNSTILE_SITE_KEY>
```

### 4. Deploy Free on Vercel

1. Import your GitHub repository at [vercel.com](https://vercel.com/).
2. Set **Root Directory** to `web` (Framework preset: `Next.js`).
3. Add `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` (and optional `NEXT_PUBLIC_TURNSTILE_SITE_KEY`) as **Config** environment variables.
4. Click **Deploy**.
5. In Supabase → **Authentication → URL Configuration**, add your live `https://<YOUR_APP>.vercel.app` URL to **Site URL** and **Redirect URLs**.

### 5. Optional Security Upgrades (All Free)

- **Cloudflare Turnstile:** Create a widget at [dash.cloudflare.com](https://dash.cloudflare.com/) → put the **Site Key** in Vercel (`NEXT_PUBLIC_TURNSTILE_SITE_KEY`, type: `Config`) and the **Secret Key** in Supabase (**Authentication → Attack Protection → Enable CAPTCHA protection → Turnstile**).
- **Google OAuth:** Create an OAuth Web Client in Google Cloud Console with redirect URI `https://<YOUR_PROJECT>.supabase.co/auth/v1/callback`, then enable **Google** in Supabase (**Authentication → Sign In / Providers**).
- **Authenticator 2FA:** Inside Pinchly → **Settings → Account & 2FA Security → Enable Authenticator 2FA**, scan the QR code with Microsoft Authenticator, Google Authenticator, or Apple Passwords.

### 6. Add Your BYOK API Keys Inside the App

Sign in to your deployed Pinchly app → open **Settings → Advanced / AI Routing**:
- **Gemini API Key** (free tier at [aistudio.google.com](https://aistudio.google.com/)) → tap **Test & Fetch Models**.
- **Groq API Key** (free tier at [console.groq.com](https://console.groq.com/)) → tap **Test & Fetch Models**.
- **Notion (optional):** Create an internal integration at [notion.so/profile/integrations](https://notion.so/profile/integrations), connect it to your Notion database (`••• → More → Connections`), then paste your token & database URL/ID.
- **Meta oEmbed (optional):** Create a Meta app at [developers.facebook.com](https://developers.facebook.com/) and paste `APP_ID|CLIENT_TOKEN`.
- Tap **Save Settings** — everything syncs privately across your devices via `user_settings` RLS.

### 7. Optional: ₹0 GitHub Actions Reel Video Worker (Deep Extract)

Meta oEmbed only returns a Reel's title, caption, and thumbnail — not its audio or on-screen text. To automatically extract spoken content, on-screen prompts, and mentioned tools from public Facebook & Instagram Reels for **\$0/month** (no server hosting, no sleep):

1. **Add GitHub Repository Secrets** — Go to your GitHub repo → **Settings → Secrets and variables → Actions → New repository secret** and add:
   - `SUPABASE_URL` — Your Supabase Project URL (`https://<YOUR_PROJECT>.supabase.co`)
   - `SUPABASE_SERVICE_ROLE_KEY` — Your Supabase **`service_role` / secret** key *(keep strictly in GitHub Secrets — never put in frontend or `NEXT_PUBLIC_` vars!)*
   - `GEMINI_API_KEY` — Your free Google AI Studio key
2. **Create a Fine-Grained GitHub Token** — Go to **GitHub → Settings → Developer settings → Personal access tokens → Fine-grained tokens → Generate new token**:
   - **Repository access:** Select **Only select repositories** → pick your Pinchly fork/repo
   - **Repository permissions:** Set **Actions** to **Read and write** *(leave everything else as No access)*
3. **Add Env Vars in Vercel** — Go to **Vercel → Project → Settings → Environment Variables** and add:
   - `GITHUB_TOKEN` — The fine-grained token you just generated
   - `GITHUB_REPO` — `<YOUR_USERNAME>/<YOUR_REPO>`
   - *(Optional)* `GITHUB_REF` — Defaults to `main`
4. **Redeploy** your latest Vercel deployment so the new variables take effect.
5. **Use it** — Open any saved Facebook or Instagram Reel note in Pinchly and tap **Deep Extract Video**. The GitHub Action runs in ~45–60 seconds and the note refreshes automatically with full video text, verbatim prompts, and verified links.

> **Security Note:** GitHub Actions Secrets are encrypted and hidden even on public repositories, and the workflow uses `workflow_dispatch` only — meaning only you (or your token) can trigger it.

### 8. Install on iPhone + Add Share Sheet (No Mac / No App Store Fee)

1. Open your live Vercel URL in **Safari** → tap **Share → Add to Home Screen**.
2. Open the **Shortcuts** app on iPhone → tap **`+`** and add these 3 actions:
   - **URL Encode** → set input to **Shortcut Input**
   - **URL** → `https://<YOUR_APP>.vercel.app/preview?url=` + **URL Encoded Text**
   - **Open URLs**
3. Tap **ⓘ (Details)** → turn **ON** **Show in Share Sheet**.

*(On iPhone, you can now share any YouTube video, article, or link straight into Pinchly via **Share → Share to Pinchly**!)*

### Local Development

```bash
cd web
npm run dev
```

---

## Android App (Flutter — `lib/`)

This repository also contains the original local-first **Flutter Android** application with:
- **Drift (SQLite)** local storage & **FlutterSecureStorage** for API keys
- **Android Share Sheet** receiver (`receive_sharing_intent`)
- **Zero-click on-device OCR** (`google_mlkit_text_recognition`)
- **YouTube transcript extraction** (`youtube_explode_dart`)
- **Riverpod + GoRouter** Feature-First Clean Architecture

```bash
flutter pub get
flutter run
```

---

## Repository Structure

```text
.
├── .github/workflows/      # On-demand ₹0 Reel Video Extractor (reel-extractor.yml)
├── scripts/                # Python video + audio + link-enrichment worker (reel_worker.py)
├── lib/                    # Flutter Android app (Clean Architecture)
├── test/                   # Flutter unit, widget & smoke tests
├── android/                # Android project & Share Sheet manifest
└── web/                    # Next.js 15 Web / PWA
    ├── public/             # PWA manifest.json & app icons
    ├── supabase/           # SQL schemas (notes, strict Auth RLS, synced user_settings)
    └── src/
        ├── app/            # Routes: /, /preview, /library, /note/[id], /settings, /login, /privacy
        ├── app/api/        # Protected APIs: /extract, /generate, /models, /export/notion, /worker/reel
        ├── components/     # AuthGate, TopBar, TabBar, ThemeProvider, NoteThumb, SecurityCard, TurnstileWidget
        ├── lib/            # Types, Supabase client, repository, synced settings, exporters, Notion blocks, model discovery
        └── styles/         # Hyper Dark & Soft Light CSS custom properties (tokens.css, globals.css)
```

---

## Privacy & Security Reminder

- This is a **public repository** — no live API keys, secret tokens, or `.env.local` files are committed.
- `.gitignore` and `web/.gitignore` exclude `.env*`, keystores, `node_modules/`, and build outputs.
- All user data is isolated per account using **Supabase Row Level Security (`auth.uid() = user_id`)**.
- Once you create your own account on a personal deployment, you can disable public sign-ups in **Supabase → Authentication** to make your instance strictly private.

---

## License

Currently unpublished (`publish_to: 'none'`). Add a license file before redistributing publicly.
