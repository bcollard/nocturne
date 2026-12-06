# Nocturne website

Static site for the app, served at <https://nocturne.runlocal.dev/>. Hand-rolled
HTML, CSS and one small script: no build step, no framework. Its layout (fixed
sidebar, ruled label/content rows, night palette) is deliberately different from
the other project sites. Headings are plain statements.

```
website/
├── index.html        the page
├── privacy.html      privacy policy
├── 404.html          uses root-absolute paths on purpose
├── styles.css        design tokens + everything else
├── app.js            theme toggle, copy buttons, install tabs, sidebar highlight, menu demo
├── robots.txt  sitemap.xml
├── assets/           favicon.svg, icon.png, apple-touch-icon.png, og-image.png
└── scripts/make_og.swift   regenerates assets/og-image.png
```

## Preview

```sh
cd website && python3 -m http.server 8765
# http://localhost:8765/
```

`assets/icon.png` is the 512 pt @2x render of `Tools/make_icon.swift`. The social
card is rendered as PNG and published as a JPEG (about 75 KB; some apps skip link
previews over 300 KB):

```sh
swift website/scripts/make_og.swift website/assets/icon.png /tmp/og.png
sips -s format jpeg -s formatOptions 85 /tmp/og.png --out website/assets/og-image.jpg
```

## Search

- Structured data: `SoftwareApplication` and `FAQPage` JSON-LD in `index.html`. The
  FAQ markup mirrors the visible Questions list; change both together.
- The deploy stamps the latest release into the nav and into `softwareVersion`, and
  each page's last commit date into `sitemap.xml`.

## Deploying

`.github/workflows/deploy-website.yaml` publishes `website/` on every push to `main`
that touches it, after every successful release (to stamp the version in the nav),
or by hand from the Actions tab.

```
push to main  ->  Actions  ->  gs://nocturne-runlocal-dev  ->  load balancer + Cloud CDN  ->  nocturne.runlocal.dev
```

It authenticates with Workload Identity Federation (no stored keys), mirrors the
folder with `gsutil rsync -d` and sets `Cache-Control` (10 minutes for pages, a day
for images). `README.md` and `scripts/` stay out of the bucket.

| Piece | Where |
| --- | --- |
| Bucket `nocturne-runlocal-dev`, service account `gha-push-gcs-nocturne`, repo binding | `cicd/setup-gcp-wif.sh` (idempotent) |
| Backend bucket, managed certificate, host rule | `gcp-load-balancer-bco` |
| DNS A record `nocturne.runlocal.dev` -> `35.227.220.156` | Cloud DNS zone `runlocal-dev` (not in Terraform) |

## Analytics

Every page loads Google Tag Manager container `GTM-K7WGBDF4`, which sends to the
Google Analytics property `G-Q59Q3MQPPV`. Tags are managed in Tag Manager, not in
the HTML. `privacy.html` says the site uses Google Analytics; update it if the
container ever loads anything else. The app itself makes no network connections.
