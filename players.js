// Finds the players and the score bug in the big game's picture, so small windows can keep off them.
// The looking is done by players.swift, built the first time it's needed. That takes Apple's
// command line tools (or Xcode); without them this stays off.

const { execFile, spawn } = require('child_process');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const SOURCE = path.join(__dirname, 'players.swift');
const run = (cmd, args) => new Promise((ok, no) =>
  execFile(cmd, args, { timeout: 120000 }, (err, out) => (err ? no(err) : ok(out))));

// Builds the finder into dir, once per version of its source. Returns its path
async function build(dir) {
  if (process.platform !== 'darwin') throw new Error('Needs a Mac');
  const version = crypto.createHash('sha256').update(fs.readFileSync(SOURCE)).digest('hex').slice(0, 12);
  const bin = path.join(dir, 'players-' + version);
  if (fs.existsSync(bin)) return bin;
  await run('/usr/bin/xcode-select', ['-p']);   // fails without the tools (swiftc would ask to install them)
  await run('/usr/bin/xcrun', ['swiftc', '-O', SOURCE, '-o', bin + '.tmp']);
  fs.renameSync(bin + '.tmp', bin);
  return bin;
}

let ready = null;    // the build, started on first use
let finder = null;   // { proc, answer }: the running finder, one picture at a time
function start(bin) {
  const proc = spawn(bin, [], { stdio: ['pipe', 'pipe', 'ignore'] });
  const f = { proc, answer: null };
  let text = '';
  const done = v => { const a = f.answer; f.answer = null; if (a) a(v); };
  proc.stdout.on('data', d => {
    text += d;
    const end = text.indexOf('\n');
    if (end < 0) return;
    const line = text.slice(0, end);
    text = text.slice(end + 1);
    try { done(JSON.parse(line)); } catch { done(null); }
  });
  const gone = () => { if (finder === f) finder = null; done(null); };
  proc.on('error', gone);
  proc.on('exit', gone);
  proc.stdin.on('error', () => {});
  return f;
}

// kind 'P': people in a JPEG, [[left, top, right, bottom, joints, feet], ...]
// kind 'T': text in it, [[text, left, top, right, bottom], ...]
// as fractions of the picture. Null if this one couldn't be done; throws if it can't work on this Mac.
async function find(kind, jpeg, dir) {
  const bin = await (ready = ready || build(dir));
  if (!finder) finder = start(bin);
  const f = finder;
  if (f.answer) return null;   // still on the last picture
  return new Promise(resolve => {
    const late = setTimeout(() => f.proc.kill(), f.warm ? 3000 : 60000);   // the first one also loads the model
    f.answer = v => { clearTimeout(late); f.warm = true; resolve(v); };
    const head = Buffer.alloc(5);
    head.write(kind);
    head.writeUInt32BE(jpeg.length, 1);
    f.proc.stdin.write(head);
    f.proc.stdin.write(jpeg);
  });
}
function stop() { if (finder) finder.proc.kill(); }

module.exports = { find, stop };
