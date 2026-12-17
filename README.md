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

1. Press **G** (or click **Tonight's games**) and pick a game. It opens and plays with its sound on.
2. The first time, sign in to your streaming service (League Pass by default) inside the game.
   Clutch remembers sign-ins between runs.

## Using it

Nothing is on screen but the game. Move the pointer and a control bar fades in at the bottom;
it fades out again when you stop (after 2 seconds, or what you set in Settings).

**Control bar**
- Play/pause, sound on/off and volume act on the game you're listening to (or the big window).
- The three view buttons: one game, one big window plus small ones, or equal tiles.
- The list button opens tonight's games; the sliders button opens Settings.

**Picking games**
- Tonight's games open in a drawer over the game: press **G**, click the list button, or push
  the pointer against the left edge of the window. Click a game to watch and hear it;
  Shift-click adds it without sound.
- Each game opens behind a loading screen (team logos and the matchup) that lifts once its video
  is playing and fills the window. If a page needs you first, such as a sign-in or a Watch button,
  **Show page** appears after a few seconds, and the screen steps aside on its own after 30 seconds.
- Up to 4 games show at once. The game you pick last goes in the big window. With 4 showing, a new
  pick replaces the least recent one, marked **Replaced next**.
- Hover over a game for three buttons: make it the big window, listen to it, close it.
- The game you're hearing has an orange ring. Each game shows its score and clock in the corner.
- To watch any other video page, paste its link into the empty screen or into Quick jump.

**Quick jump (⌘K)**
- Type a team, a layout or a setting and press Enter. Shift-Enter adds a game without sound.
- It also opens links, mutes everything, reloads the big window and switches Fill or ad blocking.

**Keys:** G tonight's games · ⌘K quick jump · ⌘, settings · M mute all · Space play/pause · Esc close.
G, M and Space work when Clutch's own window has the focus (click a black edge or a panel);
⌘K, ⌘, and Esc work everywhere, even while a game page has the focus.

Moving games, changing the view or layout never reloads a game.

## Settings

Press **⌘,** or click the sliders button. Changes apply right away.

- **Layout:** one game, 1 big + 1/2/3, side by side, equal 3, equal 2 × 2, or a grid
  of any columns × rows. Each number of games remembers its own view.
- **Sound:** one game at a time; sound follows the big window.
- **On screen:** the score (off, compact or full with team colors and records), how soon the
  controls hide, and whether scores flash when they change.
- **Video:** **Fill the window** crops the site around the video (turn it off if a site looks
  wrong); **Block ads** blocks ad and tracker requests (filter lists refresh weekly).
- **Games:** open all of tonight's games at launch, include finished ones, or open them all now.
- **Where games open:** the link each game opens. The default,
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

Games are listed live first, then later, then final, with the latest start time first in each group.

## Phone remote

Pick games and switch the sound from your iPhone (or any phone) on the same Wi-Fi.

1. In Clutch, open Settings (⌘,) and find **Phone remote**. It shows a QR code, an address
   and a 6-digit code.
2. Scan the QR code with your iPhone's camera and open the link. It pairs by itself.
   Or open the address in Safari and type the code.
3. In Safari, tap Share, then **Add to Home Screen**. The remote then opens full screen like an app.

On the remote:
- **On your Mac** mirrors what's on screen. The orange ring is the game you're hearing.
  Tap a tile to hear it and make it big; press and hold to close it.
- **1 big / Equal** changes the view for the number of games showing; **Mute** silences everything.
- Tap any game in the list to watch it on your Mac with its sound.

Each code works once. **New code** makes another, and **Unpair all** signs every phone out.
A paired phone can only do what Clutch's own controls do (open one of tonight's games, listen,
close, change the view or layout, mute); it can't open other web addresses. Turn **Remote
control** off to stop Clutch listening on the network. The remote uses port 8787; if macOS asks
whether Clutch may accept incoming connections, allow it.

## Troubleshooting

- **Black video on a paid service:** some services block playback in apps like this one
  because of their copy protection. Try the service's own app or browser for that one.
- **`npm install` stops at Electron:** run `sh scripts/ensure-electron.sh`, then `npm run install-app`.
- **New icon:** replace `build/icon.png` and `build/icon.icns` with your own, then run `npm run install-app`.
  `npm run icon` redraws the default basketball icon (needs Xcode's Swift).
