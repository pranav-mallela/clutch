// Today's NBA games, from ESPN's public scoreboard feed.
// Each game gets a link built from "gameUrl" in config.json.

const fs = require('fs');
const path = require('path');

const SCOREBOARD = 'https://site.web.api.espn.com/apis/site/v2/sports/basketball/nba/scoreboard';

// ESPN abbreviations that differ from the NBA's own team codes
const NBA_CODE = { GS: 'GSW', NY: 'NYK', NO: 'NOP', SA: 'SAS', UTAH: 'UTA', WSH: 'WAS' };

// config.json holds your settings; it is created from config.example.json the first time.
// The app's Settings panel reads and writes it, so you rarely need to open it by hand.
const configPath = () => process.env.MV_CONFIG || path.join(__dirname, 'config.json');

function validate(cfg) {
  if (typeof cfg.gameUrl !== 'string' || !/^https?:\/\//.test(cfg.gameUrl.trim()))
    throw new Error('The game link must be a web address starting with http:// or https://');
}

function readConfig() {
  const file = configPath();
  if (!fs.existsSync(file) && !process.env.MV_CONFIG)
    fs.copyFileSync(path.join(__dirname, 'config.example.json'), file);
  const cfg = JSON.parse(fs.readFileSync(file, 'utf8'));   // read fresh each time, so edits apply
  validate(cfg);
  return cfg;
}

// Save settings from the app, keeping any other keys in the file
function writeConfig(updates) {
  let cfg = {};
  try { cfg = readConfig(); } catch {}
  const next = { ...cfg, gameUrl: String(updates.gameUrl || '').trim(), includeFinished: !!updates.includeFinished };
  validate(next);
  const file = configPath(), tmp = file + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(next, null, 2) + '\n');
  fs.renameSync(tmp, file);   // write-then-rename, so a crash can't leave half a file
  return { gameUrl: next.gameUrl, includeFinished: next.includeFinished };
}

function getSettings() {
  const cfg = readConfig();
  return { gameUrl: cfg.gameUrl, includeFinished: !!cfg.includeFinished, file: configPath() };
}

function buildUrl(template, vars) {
  return template.replace(/\{(\w+)\}/g, (m, k) =>
    k in vars ? encodeURIComponent(vars[k]) : m);
}

// all: include finished games as well as live and upcoming ones
async function todaysGames({ all = false } = {}) {
  const cfg = readConfig();
  const res = await fetch(SCOREBOARD);
  if (!res.ok) throw new Error('Scoreboard request failed (' + res.status + ')');
  const data = await res.json();
  // The league's logo for the loading screen: the dark-background version if ESPN has one
  const logos = ((data.leagues || [])[0] || {}).logos || [];
  leagueLogo = (logos.find(l => (l.rel || []).includes('dark')) || logos[0] || {}).href || leagueLogo;
  const date = (data.day && data.day.date) || new Date().toISOString().slice(0, 10);

  const order = { in: 0, pre: 1, post: 2 };
  const games = (data.events || []).map(e => {
    const comp = e.competitions[0];
    const entry = s => comp.competitors.find(c => c.homeAway === s);
    const H = entry('home'), A = entry('away');
    const home = H.team, away = A.team;
    const record = c => ((c.records || []).find(r => r.type === 'total') || {}).summary || '';
    const code = t => (NBA_CODE[t.abbreviation] || t.abbreviation).toLowerCase();
    const st = e.status.type;   // state: pre | in | post
    return {
      home: home.name.toLowerCase(), away: away.name.toLowerCase(),
      homeCode: code(home), awayCode: code(away), date, espnId: e.id,
      state: st.state, status: st.shortDetail, start: e.date,
      // For the sidebar's score ticker
      homeScore: H.score ?? '', awayScore: A.score ?? '',
      homeAbbr: home.abbreviation, awayAbbr: away.abbreviation,
      homeLogo: home.logo || '', awayLogo: away.logo || '',
      homeRecord: record(H), awayRecord: record(A),
      homeName: home.shortDisplayName || home.name, awayName: away.shortDisplayName || away.name,
      homeColor: home.color ? '#' + home.color : '', awayColor: away.color ? '#' + away.color : '',
    };
  })
    .filter(g => all || cfg.includeFinished || g.state !== 'post')
    // Live first, then later, then final; within each, the latest start time first
    .sort((a, b) => order[a.state] - order[b.state] || b.start.localeCompare(a.start));
  for (const g of games) g.url = buildUrl(cfg.gameUrl, g);
  return games;
}

let leagueLogo = '';   // from the last scoreboard, served live by ESPN like the team logos
module.exports = { SCOREBOARD, todaysGames, getSettings, writeConfig, getLeagueLogo: () => leagueLogo };
