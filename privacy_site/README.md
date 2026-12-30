# BandUp privacy policy & terms site

Static pages, no build step:
- `index.html`: Privacy Policy
- `terms.html`: Terms of Use (includes the Gemma Prohibited Use Policy, as
  Gemma's licence requires)
- `favicon.png`: app icon for the browser tab

## Publisher and contact
Publisher and contact email are filled in both pages ("Contact" sections and
the intro). Change them there if they change.

## Deploy on Vercel
Dashboard: *Add New → Project → Import* this repo, set **Root Directory** to
`privacy_site`, Framework preset **Other**, no build command. Or from this
folder: `npx vercel --prod`.

Both pages are then live:
- `https://<your-domain>/`: privacy policy
- `https://<your-domain>/terms.html`: terms of use

## Use the URL in the app
Pass only the privacy URL at build time; the app finds `terms.html` next to it
(override with `--dart-define=TERMS_URL=...` if you host it elsewhere):

```sh
fvm flutter build appbundle --dart-define=PRIVACY_POLICY_URL=https://<your-domain>/
```

In the app:
- Welcome: "By continuing, you agree to our **Terms of use** and **Privacy policy**"
- Your data: **Privacy policy** · **Terms of use** · **Open-source licences**
  (the licences page includes the AI model notices)

Without the define the web links are hidden in release builds and show an
explanation in debug builds; store builds must set it.

Also enter the privacy URL in Play Console (App content → Privacy policy) and
App Store Connect (App Privacy). Store form answers: `docs/store_privacy_answers.md`.
