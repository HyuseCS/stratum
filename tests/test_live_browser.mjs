import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import vm from "node:vm";

const path = fileURLToPath(new URL("../skills/st-impeccable/scripts/live-browser.js", import.meta.url));
const text = readFileSync(path, "utf8");

function inject(marker) {
  const seen = [];
  const window = {
    __IMPECCABLE_TOKEN__: "tok",
    __IMPECCABLE_PORT__: 8400,
    __IMPECCABLE_LIVE_SESSION__: { createLiveBrowserSessionState: () => (seen.push("session"), {}) },
    __IMPECCABLE_LIVE_DOM__: { createLiveBrowserDomHelpers: () => null },
  };
  const context = {
    window,
    sessionStorage: { getItem: (key) => (key === "impeccable-live-exited" ? marker : null) },
    console: { error() {} },
    get document() {
      seen.push("document");
      return {};
    },
  };
  vm.runInNewContext(text, context, { filename: path });
  return { window, seen };
}

test("F21 fresh exit marker stops the script and clears the init flag", () => {
  const { window, seen } = inject(`tok ${Date.now()}`);
  assert.deepEqual(seen, []);
  assert.equal(window.__IMPECCABLE_LIVE_INIT__, false);
});

for (const [name, marker] of [
  ["marker over one minute old", `tok ${Date.now() - 61_000}`],
  ["marker of another token", `other ${Date.now()}`],
  ["no marker", null],
]) {
  test(`F21 ${name} lets the script go on`, () => {
    assert.deepEqual(inject(marker).seen, ["session", "document"]);
  });
}

const source = text.match(/^  function setLiveState\(next\) \{\n[\s\S]*?^  \}$/m)?.[0];

function setState(hidden, next) {
  const context = {
    window: {},
    state: "GENERATING",
    liveBarHiddenByHelper: hidden,
    highlight: true,
    hideHighlight: () => (context.highlight = false),
    retryDeclinedAgentTargets() {},
    syncPageInteractionCursor() {},
    syncSteerQueueHint() {},
  };
  vm.runInNewContext(`${source}\nsetLiveState(${JSON.stringify(next)});`, context);
  return [context.state, context.window.__IMPECCABLE_LIVE_STATE__, context.highlight];
}

test("F31 hidden bar turns PICKING into IDLE and drops the outline", () => {
  assert.deepEqual(setState(true, "PICKING"), ["IDLE", "IDLE", false]);
});

test("F31 visible bar keeps PICKING", () => {
  assert.deepEqual(setState(false, "PICKING"), ["PICKING", "PICKING", true]);
});

test("F31 hidden bar keeps every other state", () => {
  for (const next of ["IDLE", "CONFIGURING", "EDITING", "GENERATING", "CYCLING", "SAVING", "CONFIRMED"]) {
    assert.deepEqual(setState(true, next), [next, next, true]);
  }
});
