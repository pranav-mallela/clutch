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
- The three view buttons: one game, one game filling the window with small ones floating
  over it, or equal tiles.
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
- The game you're hearing has an orange ring. The smaller games (and equal tiles) show their score and clock; the big
  window doesn't, since the broadcast has its own.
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
- **Alert when a game restarts:** when the game clock runs again (or free throws are shot) after a
  timeout, quarter break or halftime, the game glows, and you hear a horn if it's in the big window. It uses the same ESPN
  clock as the score on each game, so it can come a little before or after your stream.
- **Hide small games over the action:** a small game fades out while a player or ref in the big game is behind
  it, and comes back when they move on or you move the mouse. The Mac finds the players itself; nothing
  is sent anywhere. People along the far sideline (coaches, a ref, the crowd) don't count. It needs Apple's command line tools (`xcode-select --install`).
- **Where small games sit:** one goes in the top right corner. With two, the second takes a bottom
  corner. Clutch reads the broadcast's clock to see where its score bug is, and keeps off it. Three
  go down the right side, above the bottom corner.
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

Pick games and switch the sound from your phone, on the same Wi-Fi as your Mac. There are two
ways: the **Clutch iPhone app**, or a web remote that works in any phone's browser.

### iPhone app

The app finds your Mac by itself, so there's no address to type. It isn't on the App Store, so you
build it onto your phone with Xcode, once:

1. Install [Xcode](https://apps.apple.com/app/xcode/id497799835) and open it. In
   Xcode → Settings → **Accounts**, press **+** and sign in with your Apple ID. A free account works.
2. Plug your iPhone into the Mac, unlock it and tap **Trust**. Then on the iPhone, turn on
   Settings → Privacy & Security → **Developer Mode** and let it restart.
3. Open `ios/ClutchRemote.xcodeproj`. Click **ClutchRemote** at the top of the left sidebar, open
   **Signing & Capabilities** and pick your team (your name, Personal Team) under **Team**. If Xcode
   says the bundle identifier isn't available, change it to something of your own, like
   `com.yourname.clutchremote`.
4. Choose your iPhone at the top of the window and press **Run** (⌘R).
5. The first time, iOS won't open it: on the iPhone, go to Settings → General →
   **VPN & Device Management**, tap your Apple ID under Developer App and tap **Trust**.

With a free Apple ID the app stops opening after 7 days. Plug the phone in and press Run again to renew it.

To pair, open Clutch on your Mac with **Remote control** on (Settings ⌘, → **Phone remote**). Open
the app and allow it to find devices on your local network. Tap your Mac when it shows up, then type
the 6-digit code from Clutch's Settings.

On the app:
- **On your Mac** mirrors what's on screen. The orange ring is the game you're hearing.
  Tap a game to hear it; with one big window it also becomes the big one. Press and hold to close it.
- The three view buttons, the same as Clutch's control bar: one game, one big window plus small
  ones, or equal tiles.
- The **sound button** mutes everything; tap it again to bring back the game you were hearing.
- Tap any game in the list to watch it on your Mac with its sound.
- **Unpair this iPhone** at the bottom signs it out, so another phone can pair.

### Web remote (any phone)

1. When Clutch opens, a **Pair your phone** card shows a QR code, an address and a 6-digit code
   (it closes by itself once a phone pairs). Later, find the same in Settings (⌘,) → **Phone remote**.
   Turn off **Show at launch** on the card, or **Show pairing code at launch** in Settings, to skip it.
2. Scan the QR code with your phone's camera and open the link. It pairs by itself.
   Or open the address in the browser and type the code.
3. On an iPhone, tap Share in Safari, then **Add to Home Screen**. The remote then opens full screen like an app.

On the web remote:
- **On your Mac** mirrors what's on screen, with small games in the same corners as on the Mac, drawn bigger so they're easy to tap. Tap a tile to hear it (with one big window it also
  becomes the big one); press and hold to close it.
- The three view buttons, the same as Clutch's control bar: one game, one big window plus small
  ones, or equal tiles.
- The **sound button** mutes everything; tap it again to bring back the game you were hearing.
- The **volume** slider, or **−** and **+**, turns the game you're hearing up or down. It's the same volume as Clutch's
  own slider, not the Mac's.
- Tap any game in the list to watch it on your Mac with its sound.

### One phone at a time

Clutch pairs with one phone at a time: the iPhone app or the web remote. While one is paired,
Clutch shows no code and any other phone is turned away. To switch phones, unpair the current one,
either from the phone (**Unpair this iPhone** at the bottom of the app, **Unpair this phone** on
the web remote) or in Clutch's Settings → Phone remote → **Unpair**. Each code works once;
**New code** makes another.

A paired phone can only do what Clutch's own controls do (open one of tonight's games, listen,
close, change the view or layout, mute, change the volume); it can't open other web addresses. Turn **Remote
control** off to stop Clutch listening on the network. The remote uses port 8787; if macOS asks
whether Clutch may accept incoming connections, allow it.

## Troubleshooting

- **The iPhone app doesn't find your Mac:** check that both are on the same Wi-Fi, that Remote
  control is on in Clutch, and that the app is allowed in the iPhone's Settings → Privacy & Security →
  **Local Network**. If you changed Clutch's code, quit it (⌘Q) and open it again.
- **Black video on a paid service:** some services block playback in apps like this one
  because of their copy protection. Try the service's own app or browser for that one.
- **`npm install` stops at Electron:** run `sh scripts/ensure-electron.sh`, then `npm run install-app`.
- **New icon:** replace `build/icon.png` and `build/icon.icns` with your own, then run `npm run install-app`.
  `npm run icon` redraws the default basketball icon (needs Xcode's Swift).
