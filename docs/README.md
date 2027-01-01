# Website and documentation

Existing Docusaurus 2 site: package landing at `/`, guides at `/docs/`, and a
separately built Flutter Web console at `/playground/`. Published site: <https://nostr.gwhyyy.com/>. Build the domain-root version
locally and validate it before any deployment.

### Installation

Use Node 22 or later.

```
$ npm ci
```

### Local Development

```
$ npm start
```

This command starts a local development server and opens up a browser window. Most changes are reflected live without having to restart the server.

### Build

```
$ npm run build
$ node scripts/check-site.mjs --site-only
$ node --test scripts/search.test.cjs scripts/playground-boot.test.cjs scripts/analytics.test.cjs scripts/consent.test.cjs
```

This command generates static content into the `build` directory and can be served using any static contents hosting service.

`/search/` searches documentation titles and summaries locally in the browser.
Its query is kept in the URL for reload/back navigation; no search service or
analytics receives it. The utility page is `noindex` and excluded from the sitemap.
The index is built from Docusaurus metadata, so doc permalinks and base prefixes
are shared with normal navigation rather than maintained as a second route list.

IBM Plex Sans is self-hosted under `static/fonts/` (OFL included). No external
font request is needed. Heading/body fonts share this family; code remains monospace.

After assembling the Flutter build, run `node scripts/check-site.mjs` without
`--site-only`; this release gate also requires the playground entry point and JS.
Keep the playground loading/error card outside the engine-owned `#flutter-host`:
Flutter clears that host during initialization. Native Home/Documentation links
remain available while loading, after startup, and if the engine fails.

### Deployment

Follow [`../ops/DEPLOY.md`](../ops/DEPLOY.md) for assembly, nginx, TLS, approval
gates, live checks and rollback. Static files need no Node production process.

GitHub Pages is retired. The old Pages branch and automatic deployment
workflow were removed from the canonical repository; do not recreate them
or publish to `anasfik.github.io/nostr`. The self-hosted domain is the only
production target. Deploy only with explicit approval following the
assembly, validation and rollback procedure in `ops/DEPLOY.md`.
