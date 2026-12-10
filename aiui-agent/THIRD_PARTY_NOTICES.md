# Third-party code and credits

| Code | Source | License |
|---|---|---|
| `aiui-agent/lib/listen.js`, `aiui-agent/lib/speak.js` | [flaibot/rokid-glasses-bots](https://github.com/flaibot/rokid-glasses-bots) `hermes-bot/lib/` (unchanged, header added) | MIT, (c) 2026 Rokid Glasses bots contributors |
| `aiui-agent/lib/webp.js` | [yodaos-project/AIUI](https://github.com/yodaos-project/AIUI) `samples/scanner/lib/webp.js` (unchanged, header added) | Apache-2.0 |
| `aiui-agent/lib/vendor/webpjs/` | WebPJS by Dominik Homberger, as packaged in the AIUI scanner sample | WebM BSD-style licence + IP grant (see its README) |

Patterns borrowed (not code):

- **flaibot/rokid-glasses-bots `hermes-bot`**: QR pairing with secrets kept out of the `.aix`;
  glasses Wi-Fi off so traffic rides Hi Rokid -> phone Tailscale; plain `http://` via
  `tailscale serve --http` with the MagicDNS name (bare tailnet IPs failed in their testing);
  `/v1/responses` + named conversation + glasses `instructions`; page `schema.data.prompt` so
  "Hi Rokid, ask Hermes ..." lands in the page; temple-tap state machine; Studio deploy steps.
- **yodaos-project/AIUI** `aiui-dev` + `aiui-cloud-integration` skills: every API, component, WXSS
  property and the monochrome-green design language used here.
- **qiuyanli1990/rokid-agora**: evidence that the Ink host supports WHIP/WebRTC full-duplex audio and
  local tools for realtime voice (design reference for Phase 4; no code used).
- **Bluear7878/Rokid_project**: `aix-cli` + ADB device workflow (check / pack / install / launch / logs).
