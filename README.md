# Clutch

Watch several NBA games at once on your Mac. Pick games from a live-score sidebar,
hear one at a time, and let the game you're watching take the big window.

Clutch is an independent app, not affiliated with or endorsed by the NBA. It opens
whichever streaming service you point it at (NBA League Pass by default), so you need
your own subscription to that service.

## Install (macOS)

You need [Node.js](https://nodejs.org) 18 or newer and git. Then, in Terminal:

```bash
git clone https://github.com/pranav-mallela/clutch.git ~/clutch
cd ~/clutch
npm install
npm run install-app
```

That puts **Clutch** in your `~/Applications` folder. Open it like any app:
press Cmd+Space and type **Clutch**, or find it in Launchpad. Drag it to your Dock to keep it there.

The app runs the code in the folder you cloned, so keep that folder where it is.
If you move it, run `npm run install-app` again from the new place.

To update later:

```bash
cd ~/clutch && git pull && npm install
```

To run without installing: `npm start`.

## First run

1. Click a game in the sidebar. It opens and plays with its audio on.
2. The first time, sign in to your streaming service (League Pass by default) inside the cell.
   Clutch remembers sign-ins between runs.

## Using it

**Picking games**
- Each launch starts with one empty cell. Click games in the sidebar to show them, up to 4.
- The game you click gets the audio (🔊) and becomes the most recent.
- Cells are placed by recency: the most recent game is in the big window, the rest follow in order.
  Clicking a game that's already showing brings it up to the big window.
- With 4 showing, a new game removes the least recent one, which is marked "next out".

**Views**
- Each display size (2, 3 or 4 games) has its own view, remembered separately:
  **1 big** (one big window plus small ones) or **Equal** (equal tiles, like a video call's gallery).
  Pick it in the Layout menu, or flip the current size with the "▣ 1 big / ▦ Equal" button.
- Moving cells, changing the view, the Layout menu and Columns/Rows never reload a game.

**Sidebar**
- All of today's games with live scores, refreshed every 20 seconds. Changed scores flash.
- « collapses it to a thin tab.

**Each cell's bar**
- 🔊 audio on/off ("One audio at a time" mutes the others for you).
- ▶/⏸ and the volume slider control the cell's video, even inside embedded players.
- **Fill** makes the video fill the cell and hides the page around it (turn it off if a site looks wrong).
- You can also paste any video page link into a cell's bar and press Enter.

**Toolbar**
- **Today's games** opens one cell per live or upcoming game. Tick **On start** to do this at every launch.
- **Block ads** blocks ad and tracker requests and hides ad slots (filter lists refresh weekly).
- **⚙ Settings**: the game link and options (see below).
- Ctrl+H (Cmd+H) hides the toolbar; **Hide cell bars** hides the cell bars.

## Settings

Open **⚙ Settings** in the toolbar to choose where each game's link goes. The default,
`https://www.nba.com/game/{awayCode}-vs-{homeCode}`, opens nba.com, where you press
Watch (League Pass) on the game. Click a placeholder to insert it:

| Placeholder | Example |
|---|---|
| `{home}` / `{away}` | team name in lower case: `76ers`, `knicks` |
| `{homeCode}` / `{awayCode}` | team code in lower case: `phi`, `nyk` |
| `{date}` | game day: `2026-12-16` |
| `{espnId}` | ESPN game ID, e.g. `https://www.espn.com/nba/game?gameId={espnId}` |

Settings are saved in `config.json` in the app's folder (created from `config.example.json`
the first time). Game data comes from ESPN's public scoreboard.

## Troubleshooting

- **Black video on a paid service:** some services block playback in apps like this one
  because of their copy protection. Try the service's own app or browser for that one.
- **`npm install` stops at Electron:** run `sh scripts/ensure-electron.sh`, then `npm run install-app`.
- **New icon:** replace `build/icon.png` and `build/icon.icns` with your own, then run `npm run install-app`.
  `npm run icon` redraws the default basketball icon (needs Xcode's Swift).
