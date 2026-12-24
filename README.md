<div align="center">

# Artificial Analysis app

**AI model benchmarks on your phone: intelligence, speed, latency and price.**

[![CI](https://github.com/RohanArora13/artificial-analysis-app/actions/workflows/ci.yml/badge.svg)](https://github.com/RohanArora13/artificial-analysis-app/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Flutter 3.41+](https://img.shields.io/badge/Flutter-3.41%2B-02569B?logo=flutter&logoColor=white)
![Cloudflare Workers](https://img.shields.io/badge/Cloudflare-Workers-F38020?logo=cloudflare&logoColor=white)

<img src="docs/images/home.png" width="24%" alt="Home, with charts of intelligence and cost">
<img src="docs/images/models.png" width="24%" alt="Models ranked by intelligence">
<img src="docs/images/compare.png" width="24%" alt="Three models compared side by side">
<img src="docs/images/media-dark.png" width="24%" alt="Image model rankings in a dark theme">

<sub>Data in the screenshots: <a href="https://artificialanalysis.ai">Artificial Analysis</a>, December 2026</sub>

</div>

An unofficial, open-source Flutter app for iOS and Android, with its own small backend.

- **Rankings** for language, image, video, speech and music models
- **Interactive charts** you can slide over, and fill with the models you choose
- **Side-by-side comparison** of up to four models
- **Six themes**, light and dark
- **Works offline** with the last data it loaded
- **No sign-in and no tracking**

## How it works

```mermaid
flowchart LR
  A["Flutter app<br/>no key"] -->|"GET /v1/…"| B["Cloudflare Worker<br/>cache, holds the key"]
  B -->|"every 15 min"| C["Artificial Analysis<br/>official MCP server"]
```

The app only reads the backend's cache, so more users never means more API calls.

## Run it locally

You need Flutter 3.41+ and Node 22+. You don't need a key: a mock server supplies made-up models.

**1. Mock data server**

```sh
cd backend
npm install
cp .dev.vars.example .dev.vars
npm run mock
```

**2. Backend**, in a second terminal

```sh
cd backend
npm run dev
```

**3. App**, in a third terminal. The first command fills the backend's cache.

```sh
curl "http://localhost:8787/__scheduled?cron=*/15+*+*+*+*"
cd app
flutter run
```

<details>
<summary>Android emulator, iPhone and Xcode 27 notes</summary>

- **Android emulator:** add `--dart-define=API_URL=http://10.0.2.2:8787` to `flutter run`.
- **A real iPhone:** put `DEVELOPMENT_TEAM = <your team ID>` in `app/ios/Flutter/Local.xcconfig`.
  Git ignores that file.
- **Xcode 27 on Apple silicon:** if the build says `does not contain architectures "arm64 x86_64"`,
  run `export FLUTTER_XCODE_ARCHS=arm64` first.

</details>

## Deploy

1. Create a key in your [Artificial Analysis account](https://artificialanalysis.ai/data-api).
2. Deploy the backend and store the key as a secret. The cache fills within 15 minutes, and
   `/v1/status` shows progress.

   ```sh
   cd backend
   npx wrangler deploy
   npx wrangler secret put AA_API_KEY
   ```

3. Build the app with your backend's address. Use `appbundle` instead of `ipa` for Android.

   ```sh
   cd app
   flutter build ipa --dart-define=API_URL=https://your-worker.workers.dev
   ```

To try your key locally first, run `npm run key` in `backend/`. It saves the key to `.dev.vars`,
which git ignores. Never put the key in the app or the repository.

## Data and call limits

| What | How often | Calls |
| --- | --- | --- |
| Look for new language models | Every 15 minutes | 1, plus a few when there is one |
| Read everything again, including scores, prices and media | Every week | About 26 |

A Free key allows 100 calls a day, and the 15-minute checks use 96. When the limit is reached, checks
pause until the next 24-hour window. The **More** page shows when the last check was. To change this,
set `DAILY_CALLS` and `REFRESH_HOURS` in [`backend/wrangler.toml`](backend/wrangler.toml).

Your key's plan decides what the app can show:

| Plan | Sections |
| --- | --- |
| Free | Models, comparison and all media rankings |
| Pro | Also individual benchmarks and context windows |
| Commercial | Also API providers |

Only the Free plan has been tested with the real server. On Pro, a full read takes more than 50
calls, which is over the limit for one run on Cloudflare's free plan.

## Project layout

| Path | What it is |
| --- | --- |
| `app/lib/src/screens` | One file per section |
| `app/lib/src/widgets` | Charts, controls and brand elements |
| `app/lib/src/data` | API models, metrics and the offline copy |
| `app/lib/src/theme.dart` | Color themes. Add one to `AppTheme` and it shows up in the picker |
| `backend/src/refresh.ts` | Schedule, call budget and cache |
| `backend/src/datasets.ts` | Which MCP tool fills which dataset |
| `backend/src/mcp.ts` | MCP client |

Contributions are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## License

The code is under the [MIT license](LICENSE). It does not cover:

- **Data**, which belongs to Artificial Analysis. Its
  [terms](https://artificialanalysiscdn.com/legal/ProDataPlatformTerms.pdf) require attribution, and
  written consent for public products that mainly rank or compare models. Get that consent before you
  publish a build or run a public backend.
- **Names and logos**, which belong to Artificial Analysis and the model creators. Rebrand your fork.
- **Fonts.** [Inter](app/assets/fonts/OFL-Inter.txt) and
  [Newsreader](app/assets/fonts/OFL-Newsreader.txt) are under the SIL Open Font License.
