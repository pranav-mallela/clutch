// Is a game in a break (timeout, between quarters, halftime), or has it restarted?
// ESPN's public play-by-play lists every timeout and end of period; the break is over
// once the game clock runs again, or free throws are shot (the clock is stopped for those).

const PLAYS = id => `https://sports.core.api.espn.com/v2/sports/basketball/leagues/nba/events/${id}/competitions/${id}/plays?limit=1000`;

const { SCOREBOARD } = require('./games');
const typeOf = p => (p.type && p.type.text) || '';
const clockOf = p => (p.clock && p.clock.displayValue) || '';
const periodOf = p => (p.period && p.period.number) || 0;
const timeOf = p => Date.parse(p.wallclock) || 0;
const isBreak = p => /timeout|end period/i.test(typeOf(p));

// "4:13" or "46.2" -> seconds
const seconds = t => String(t).split(':').reduce((s, n) => s * 60 + parseFloat(n), 0);

// Has the game clock run since break b? Substitutions and reviews leave it stopped, and a new quarter shows a full clock until the ball is in play.
function clockRan(period, clock, b) {
  const s = seconds(clock);
  if (period === periodOf(b)) return !/end period/i.test(typeOf(b)) && s < seconds(clockOf(b));
  return period > periodOf(b) && s < (period > 4 ? 300 : 720);
}

// Free throws straight after a timeout: the game is back, though the clock is still stopped
const freeThrow = (p, b) => /free throw/i.test(typeOf(p)) && timeOf(p) > timeOf(b);

// Looks at the latest break only. now: { period, clock } from the scoreboard, the same
// clock the score on each game shows. Returns null before the first break and after the
// game, else { id, over, at }: at is when play started again (ms), once it's over
function latestBreak(plays, now) {
  if (plays.some(p => /end game/i.test(typeOf(p)))) return null;
  let i = plays.length - 1;
  while (i >= 0 && !isBreak(plays[i])) i--;
  if (i < 0) return null;
  const b = plays[i];
  const next = plays.slice(i + 1).find(p => clockRan(periodOf(p), clockOf(p), b) || freeThrow(p, b));
  const over = !!next || clockRan(now.period, now.clock, b);
  return { id: String(b.id), over, at: next ? timeOf(next) : over ? Date.now() : 0 };
}

const getJson = async url => {
  const res = await fetch(url, { signal: AbortSignal.timeout(8000) });
  if (!res.ok) throw new Error('Request failed (' + res.status + ')');
  return res.json();
};

// espnIds -> { espnId: latestBreak }; games that couldn't be read are left out
async function gameBreaks(ids) {
  const out = {};
  const board = await getJson(SCOREBOARD).catch(() => ({}));
  await Promise.all(ids.map(async id => {
    const e = (board.events || []).find(e => e.id === id);
    if (!e) return;   // try again on the next check
    try {
      const plays = (await getJson(PLAYS(id))).items || [];
      out[id] = latestBreak(plays, { period: e.status.period, clock: e.status.displayClock });
    } catch {}
  }));
  return out;
}

module.exports = { gameBreaks, latestBreak };
