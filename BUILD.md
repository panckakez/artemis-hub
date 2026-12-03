# Artemis Build — obfuscation + distribution

## Obfuscation (before distributing)

Use **Luraph** (luraph.com) — Luau-native obfuscator that works with Potassium:

1. Upload `artemis_loader.luau` and `badwave_hub.luau` separately
2. Settings: **String encryption ON**, **Control flow flattening ON**, **Variable renaming ON**, **Opaque predicates ON**
3. Download obfuscated versions
4. Rename outputs to `artemis_loader_dist.luau` / `badwave_hub_dist.luau`
5. In the obfuscated loader, the `readfile("badwave_hub.luau")` call must point to `badwave_hub_dist.luau`

Alternative: **Moonsec** (moonsec.dev) — heavier, same process.

## Key validation backend

Deploy a Cloudflare Worker at `artemis-keys.example.workers.dev` (replace with your domain):

```js
// worker.js — key validation endpoint
const KEYS = {
  // "KEY-HERE": { tier: "free"|"premium", hwid: null|"bound-hwid" }
};

export default {
  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === "/validate") {
      const key = url.searchParams.get("key");
      const hwid = url.searchParams.get("hwid");
      const entry = KEYS[key];
      if (!entry) return Response.json({ valid: false, error: "invalid key" });
      if (entry.hwid && entry.hwid !== hwid) return Response.json({ valid: false, error: "key bound to another machine" });
      if (!entry.hwid) entry.hwid = hwid; // first use binds it
      return Response.json({ valid: true, tier: entry.tier });
    }
    return new Response("not found", { status: 404 });
  }
};
```

For production: use KV storage instead of in-memory, add rate limiting, add a /buy endpoint that creates premium keys after payment (Stripe webhook or Sellpass/Sellix).

## Key generation

Free keys: generate with `AFREE-XXXX-XXXX-XXXX` pattern, add to the worker.
Premium keys: generate with `APREM-XXXX-XXXX-XXXX` pattern, deliver after purchase.

## work.ink setup

1. Create a link at work.ink that redirects to a paste/page showing the free key
2. work.ink adds a checkpoint (ad) before revealing the destination
3. The destination can be a simple page or Discord channel where keys are posted

## Distribution

- Site: https://claude.ai/artifact/UpHiKgi99y2LWEhWX33BK9
- Users download `artemis_loader_dist.luau` + `badwave_hub_dist.luau` to their Potassium scripts folder
- Load with: `loadstring(readfile("artemis_loader_dist.luau"))()`

## Anti-hook

The loader checks on startup and every 5s:
- `hookfunction` / `getgc` must be C closures (debug.info check)
- `readfile` / `game.HttpGet` must match the snapshot taken at load time
- No `debug.gethook` active on the thread

If any check fails: hub unloads, key validation is not bypassed (server-side).
