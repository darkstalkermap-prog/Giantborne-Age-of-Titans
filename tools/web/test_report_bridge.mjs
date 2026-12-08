#!/usr/bin/env node
// The report bridge, outside a browser (REPORT1; docs/systems/REPORT1.md). web/launcher.html gives the game
// window.giantbornReport.send(jsonText), the only way a report reaches the page's document store. This test runs
// the launcher's OWN lines - everything between "// <report>" and "// </report>" - against stand-ins for the page:
//   * a store that takes the write: 'sent:<id>', one document in "reports" with the report and the page's side
//     (the build's byte counts, when it was sent), the store asked for once however many sends;
//   * no store: the page's host is missing, or its use('db') answers null or rejects: 'no_store';
//   * a write refused with not_granted (and quota_exceeded, resource_exhausted, invalid_argument): 'refused:<code>',
//     not tried again;
//   * 'unavailable' is tried once more on the same document: then sent, or 'failed:unavailable';
//   * the store or a write that never answers: 'failed:timeout' (the waits shortened a thousandfold);
//   * a report that is not a JSON object, and a write that throws: 'failed:bad_report', 'failed:error';
//   * the same report sent twice at once is written once; send() never throws, its promise never rejects;
//   * the page asks for the store in the background after its load, and never before.
// Usage: node tools/web/test_report_bridge.mjs [--launcher=web/launcher.html]
// Exits 0 when every check holds (1 otherwise).

import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
let launcherPath = resolve(ROOT, 'web', 'launcher.html');
for (const arg of process.argv.slice(2)) {
  if (arg.startsWith('--launcher=')) launcherPath = resolve(arg.slice('--launcher='.length));
  else {
    console.error(`test_report_bridge: unknown option ${arg}`);
    process.exit(2);
  }
}

let checks = 0;
let failures = 0;
function check(ok, what) {
  checks += 1;
  if (!ok) {
    failures += 1;
    console.log(`FAIL  ${what}`);
  }
}
function same(a, b) {
  return JSON.stringify(a) === JSON.stringify(b);
}

const html = readFileSync(launcherPath, 'utf8');
const from = html.indexOf('// <report>');
const to = html.indexOf('// </report>');
check(from > 0 && to > from, 'web/launcher.html has the <report> block');
if (!(from > 0 && to > from)) {
  console.log(`test_report_bridge: ${checks} checks, ${failures} failures`);
  process.exit(1);
}
const source = html.slice(html.indexOf('\n', from) + 1, to);
const BUILD = { wasm: 1, pck: 2, wasmPacked: 3, pckPacked: 4, pckParts: 5 };

// The block as the page runs it, on a stand-in window. `host` becomes window.claude (left out: none);
// `scale` shortens every wait the block sets.
function page(host, { scale = 1 } = {}) {
  const listeners = {};
  const window = {
    addEventListener(type, fn) { (listeners[type] = listeners[type] || []).push(fn); },
  };
  window.parent = window;
  if (host !== undefined) window.claude = host;
  const later = (fn, ms) => setTimeout(fn, ms * scale);
  new Function('window', 'BUILD', 'setTimeout', 'clearTimeout', source)(window, BUILD, later, clearTimeout);
  return { window, listeners, bridge: window.giantbornReport };
}

// A store that keeps what is written; `answers` says how each set() ends in turn
// ('ok', a code to reject with, 'hang', 'throw').
function fakeDb(answers = ['ok']) {
  const db = { writes: [], ids: [], collections: [], uses: 0 };
  let n = 0;
  db.api = Object.freeze({
    collection(path) {
      db.collections.push(path);
      return {
        doc() {
          const id = `r${db.ids.length + 1}`;
          db.ids.push(id);
          return {
            id,
            path: `${path}/${id}`,
            set(data) {
              const answer = answers[Math.min(n, answers.length - 1)];
              n += 1;
              db.writes.push({ id, data: JSON.parse(JSON.stringify(data)) });
              if (answer === 'ok') return Promise.resolve();
              if (answer === 'hang') return new Promise(() => {});
              if (answer === 'throw') throw new TypeError('bad body');
              return Promise.reject({ code: answer, message: `refused: ${answer}` });
            },
          };
        },
      };
    },
  });
  db.host = Object.freeze({ use(name) { db.uses += 1; return Promise.resolve(name === 'db' ? db.api : null); } });
  return db;
}

const REPORT = { report: 1, game: 'Giantborn: Age of Titans', note: 'It stutters by the river.',
  summary: { fps_median: 41.5 } };
const TEXT = JSON.stringify(REPORT);

async function main() {
  // a store that takes it
  {
    const db = fakeDb();
    const { bridge, listeners } = page(db.host);
    check(typeof bridge === 'object' && typeof bridge.send === 'function', 'window.giantbornReport.send exists');
    check(Object.isFrozen(bridge), 'and cannot be replaced from outside');
    check(db.uses === 0, 'the store is not asked for while the page loads');
    check((listeners.load || []).length === 1, 'it is asked for after the page has loaded');
    const status = await bridge.send(TEXT);
    check(status === 'sent:r1', `a store that takes it: sent:<id> (${status})`);
    check(same(db.collections, ['reports']), 'in the "reports" collection');
    check(db.writes.length === 1 && db.writes[0].id === 'r1', 'one document');
    const body = db.writes[0] ? db.writes[0].data : {};
    check(body.note === REPORT.note && same(body.summary, REPORT.summary) && body.game === REPORT.game,
      'the report as the game sent it');
    check(body.launcher && same(body.launcher.build, BUILD) && body.launcher.framed === false
      && !Number.isNaN(Date.parse(body.launcher.sent_at)), "with the page's side: the build, the time, the frame");
    check(await bridge.send(TEXT) === 'sent:r2', 'a second report is a second document');
    for (const fn of listeners.load || []) fn();
    await new Promise((r) => setTimeout(r, 20));
    check(db.uses === 1, `the store is asked for once (${db.uses})`);
  }
  // no store
  {
    const { bridge } = page(undefined);
    check(await bridge.send(TEXT) === 'no_store', 'no host: no_store');
  }
  {
    let uses = 0;
    const { bridge } = page(Object.freeze({ use() { uses += 1; return Promise.resolve(null); } }));
    check(await bridge.send(TEXT) === 'no_store', "use('db') answers null: no_store");
    check(await bridge.send(TEXT) === 'no_store' && uses === 1, 'asked once');
  }
  {
    const { bridge } = page(Object.freeze({ use() { return Promise.reject(new Error('no')); } }));
    check(await bridge.send(TEXT) === 'no_store', "use('db') rejects: no_store");
  }
  {
    const { bridge } = page(Object.freeze({ use() { throw new Error('no'); } }));
    check(await bridge.send(TEXT) === 'no_store', "use('db') throws: no_store");
  }
  {
    const { bridge } = page({});
    check(await bridge.send(TEXT) === 'no_store', 'a host without use(): no_store');
  }
  // refusals
  for (const code of ['not_granted', 'quota_exceeded', 'resource_exhausted', 'invalid_argument']) {
    const db = fakeDb([code]);
    const { bridge } = page(db.host);
    const status = await bridge.send(TEXT);
    check(status === `refused:${code}`, `a write refused with ${code}: refused:${code} (${status})`);
    check(db.writes.length === 1, `${code} is not tried again`);
  }
  // unavailable: once more, on the same document
  {
    const db = fakeDb(['unavailable', 'ok']);
    const { bridge } = page(db.host, { scale: 0.01 });
    const status = await bridge.send(TEXT);
    check(status === 'sent:r1', `unavailable, then taken: sent (${status})`);
    check(db.writes.length === 2 && db.writes[1].id === 'r1' && db.ids.length === 1, 'the retry writes the same document');
  }
  {
    const db = fakeDb(['unavailable']);
    const { bridge } = page(db.host, { scale: 0.01 });
    check(await bridge.send(TEXT) === 'failed:unavailable', 'unavailable twice: failed:unavailable');
    check(db.writes.length === 2, 'tried twice, no more');
  }
  {
    const db = fakeDb(['queue_overflow']);
    const { bridge } = page(db.host, { scale: 0.01 });
    check(await bridge.send(TEXT) === 'failed:queue_overflow', 'an unknown code is treated as unavailable');
    check(db.writes.length === 2, 'and tried once more');
  }
  // no answer in time
  {
    const db = fakeDb(['hang']);
    const { bridge } = page(db.host, { scale: 0.001 });
    check(await bridge.send(TEXT) === 'failed:timeout', 'a write that never answers: failed:timeout');
  }
  {
    const { bridge } = page(Object.freeze({ use() { return new Promise(() => {}); } }), { scale: 0.001 });
    check(await bridge.send(TEXT) === 'failed:timeout', 'a store that never answers: failed:timeout');
  }
  // what is not a report, and errors
  {
    const db = fakeDb();
    const { bridge } = page(db.host);
    for (const bad of ['not json', '[1,2]', 'null', '42', undefined]) {
      check(await bridge.send(bad) === 'failed:bad_report', `not a report: failed:bad_report (${bad})`);
    }
    check(db.writes.length === 0, 'nothing written');
  }
  {
    const db = fakeDb(['throw']);
    const { bridge } = page(db.host);
    check(await bridge.send(TEXT) === 'failed:error', 'a write that throws: failed:error');
  }
  {
    const host = {};
    Object.defineProperty(host, 'use', { get() { throw new Error('gone'); } });
    let threw = false;
    let status = '';
    try {
      status = await page(host).bridge.send(TEXT);
    } catch (e) {
      threw = true;
    }
    check(!threw && status === 'no_store', 'a host that throws: no_store, nothing thrown');
  }
  // the same report twice at once: one write
  {
    const db = fakeDb();
    const { bridge } = page(db.host);
    const a = bridge.send(TEXT);
    const b = bridge.send(TEXT);
    check(a === b, 'the same report twice at once is the same send');
    const both = await Promise.all([a, b]);
    check(same(both, ['sent:r1', 'sent:r1']) && db.writes.length === 1, 'written once');
  }

  console.log(`test_report_bridge: ${checks} checks, ${failures} failures`);
  process.exit(failures === 0 ? 0 : 1);
}

main().catch((err) => {
  console.log(`FAIL  ${err && err.stack ? err.stack : err}`);
  console.log(`test_report_bridge: ${checks} checks, ${failures + 1} failures`);
  process.exit(1);
});
