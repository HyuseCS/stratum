import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const mod = await import(fileURLToPath(new URL("../hooks/st-typed.mjs", import.meta.url)));
const hooks = {};
mod.register((event, a, b) => (hooks[event] = b ?? a));
const handler = hooks["prompt.submit"];

let fails = 0;
async function check(name, fn) {
  try {
    await fn();
    console.log(`ok   ${name}`);
  } catch (err) {
    console.log(`FAIL ${name}: ${err.message}`);
    fails = 1;
  }
}

async function hex(text) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function run(e, { paths = ["/p/.stratum"], cwd, write, sid } = {}) {
  const writes = [];
  const calls = [];
  const $ = {
    fs: {
      exists: async (path) => paths.includes(path),
      write: write ?? (async (path, text) => writes.push({ path, text })),
    },
    session: { id: sid ?? (async () => "s1"), cwd: cwd ?? (async () => "/p") },
  };
  const result = { text: "ok" };
  const next = async (arg) => {
    calls.push(arg);
    return result;
  };
  const out = await handler($, e, next);
  assert.equal(calls.length, 1, "TM7 next ran once");
  assert.equal(calls[0], e, "TM7 next got the same e");
  assert.equal(out, result, "TM7 handler returned what next returned");
  return writes;
}

function stamp(writes, path = "/p/.stratum/typed/s1.json") {
  assert.equal(writes.length, 1);
  assert.equal(writes[0].path, path);
  assert.ok(writes[0].text.endsWith("\n"));
  return JSON.parse(writes[0].text);
}

await check("TM1 composer hello", async () => {
  const s = stamp(await run({ origin: { kind: "composer" }, text: "hello" }));
  assert.deepEqual(Object.keys(s).sort(), ["session", "sha256", "time"]);
  assert.equal(s.session, "s1");
  assert.equal(s.sha256, "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824");
  assert.equal(typeof s.time, "number");
  assert.equal("text" in s, false);
});

await check("TM1 composer utf-8", async () => {
  const s = stamp(await run({ origin: { kind: "composer" }, text: "é ok" }));
  assert.equal(s.sha256, await hex("é ok"));
});

await check("TM2 command line hashes the full line", async () => {
  const line = "/stratum:st #160 auto gates";
  const s = stamp(await run({ origin: { kind: "composer" }, command: { name: "stratum:st", args: "#160 auto gates" },
    text: line }));
  assert.equal(s.sha256, await hex(line));
});

for (const kind of ["sdk", "peer", "peer-send-message", "scheduled-trigger", "task-notification", "plugin",
  "unclassified", null]) {
  await check(`TM3 origin ${kind ?? "none"}: sha256 null`, async () => {
    const e = kind ? { origin: { kind }, text: "hello" } : { text: "hello" };
    const s = stamp(await run(e));
    assert.equal(s.sha256, null);
    assert.equal(s.session, "s1");
  });
}

await check("TM4 composer isMeta: sha256 null", async () => {
  const s = stamp(await run({ origin: { kind: "composer" }, isMeta: true, text: "hello" }));
  assert.equal(s.sha256, null);
});

await check("TM14 path holds the session id", async () => {
  const s = stamp(await run({ origin: { kind: "composer" }, text: "hello" }, { sid: async () => "Ab_9-z" }),
    "/p/.stratum/typed/Ab_9-z.json");
  assert.equal(s.session, "Ab_9-z");
});

for (const [name, id] of [["../x", "../x"], ["empty", ""], ["a/b", "a/b"], ["129 chars", "a".repeat(129)],
  ["undefined", undefined], ["null", null], ["number", 7]]) {
  await check(`TM15 session id ${name}: no write`, async () => {
    assert.deepEqual(await run({ origin: { kind: "composer" }, text: "hello" }, { sid: async () => id }), []);
  });
}

await check("TM15 session id 128 chars: write", async () => {
  const id = "a".repeat(128);
  stamp(await run({ origin: { kind: "composer" }, text: "hello" }, { sid: async () => id }),
    `/p/.stratum/typed/${id}.json`);
});

await check("TM16 two sessions write two files", async () => {
  const a = await run({ origin: { kind: "composer" }, text: "hello" }, { sid: async () => "s1" });
  const b = await run({ origin: { kind: "composer" }, text: "hello" }, { sid: async () => "s2" });
  assert.deepEqual([...a, ...b].map((w) => w.path), ["/p/.stratum/typed/s1.json", "/p/.stratum/typed/s2.json"]);
  assert.equal(JSON.parse(b[0].text).session, "s2");
});

await check("TM5 no .stratum: no write", async () => {
  assert.deepEqual(await run({ origin: { kind: "composer" }, text: "hello" }, { paths: [] }), []);
});

await check("TM10 cwd below the project: write at the .stratum folder", async () => {
  const s = stamp(await run({ origin: { kind: "composer" }, text: "hello" }, { cwd: async () => "/p/sub/deep" }));
  assert.equal(s.sha256, await hex("hello"));
});

await check("TM11 .git below .stratum stops the walk: no write", async () => {
  assert.deepEqual(await run({ origin: { kind: "composer" }, text: "hello" },
    { cwd: async () => "/p/sub", paths: ["/p/sub/.git", "/p/.stratum"] }), []);
});

await check("TM12 cwd at the project: absolute write", async () => {
  stamp(await run({ origin: { kind: "composer" }, text: "hello" }, { cwd: async () => "/p" }));
});

await check("TM13 session.cwd throws: no write", async () => {
  assert.deepEqual(await run({ origin: { kind: "composer" }, text: "hello" },
    { cwd: async () => { throw new Error("gone"); } }), []);
});

await check("TM6 write throws", async () => {
  await run({ origin: { kind: "composer" }, text: "hello" }, { write: async () => { throw new Error("disk"); } });
});

await check("TM6 session.id throws", async () => {
  await run({ origin: { kind: "composer" }, text: "hello" }, { sid: async () => { throw new Error("gone"); } });
});

await check("TM8 hooks.json modules", async () => {
  const conf = JSON.parse(readFileSync(fileURLToPath(new URL("../hooks/hooks.json", import.meta.url)), "utf8"));
  assert.deepEqual(conf.modules, ["./modules.mjs"]);
});

await check("TM17 modules.mjs registers token-weather then st-typed", async () => {
  const entry = await import(fileURLToPath(new URL("../hooks/modules.mjs", import.meta.url)));
  const seen = [];
  entry.register((event, a, b) => seen.push([event, typeof (b ?? a)]));
  assert.deepEqual(seen, [["session.start", "function"], ["turn.complete", "function"], ["prompt.submit", "function"]]);
});

await check("TM9 stamp on disk before next", async () => {
  let written = false;
  let seen = null;
  let calls = 0;
  const $ = {
    fs: {
      exists: async (path) => path === "/p/.stratum",
      write: () => new Promise((resolve) => setTimeout(() => { written = true; resolve(); }, 20)),
    },
    session: { id: async () => "s1", cwd: async () => "/p" },
  };
  const e = { origin: { kind: "composer" }, text: "hello" };
  const result = { text: "ok" };
  let got = null;
  const out = await handler($, e, async (arg) => {
    calls += 1;
    got = arg;
    seen = written;
    return result;
  });
  assert.equal(calls, 1);
  assert.equal(got, e);
  assert.equal(out, result);
  assert.equal(seen, true);
});

process.exitCode = fails;
