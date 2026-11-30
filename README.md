# Queen of the Park

A short score-attack web game: a spin-off minigame from *Power of the ňaf* (the big Fluffynator game).
Ketty runs laps around the dogs in the park; every lap brings a new dog, +1 s on the clock and points.

- One self-contained page: `index.html` (canvas, no build step, no dependencies).
- Target: CrazyGames (non-exclusive), later other web portals.

## Run
Open `index.html` in a browser, or serve the folder (`python3 -m http.server`).

## Controls
Arrows / WASD to run · X bark · Space Pinky tornado · E disco spin · P pause · M sound · R restart.
Touch: on-screen joystick and tap the power-up icons.

## Planned
- CrazyGames SDK (midgame + rewarded ads, user login for names)
- Online leaderboard (Supabase/Firebase) with basic anti-cheat; the top 10 is local for now

## Source images
`src/ketty.webp` – Ketty with the crown, cut out of the "Královna parku" still from the big game (embedded in `index.html`).

## Online leaderboard (Supabase)
1. Create a free project on supabase.com.
2. SQL Editor → paste `supabase/schema.sql` → Run.
3. Project Settings → API: copy the Project URL and the `anon` public key into `SB_URL` / `SB_KEY` near the top of the screens section in `index.html`.
Without them the game keeps the top 10 in the browser only. The claude.ai artifact preview can't reach Supabase (its sandbox blocks outside requests), so the world board works on GitHub Pages / CrazyGames.
