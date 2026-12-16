export function register(on) {
  on("prompt.submit", async ($, e, next) => {
    try {
      let dir = await $.session.cwd();
      for (;;) {
        if (await $.fs.exists(`${dir}/.stratum`)) {
          let sha256 = null;
          if (e.origin?.kind === "composer" && e.isMeta !== true) {
            const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(e.text));
            sha256 = [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
          }
          const stamp = { session: await $.session.id(), sha256, time: Date.now() / 1000 };
          await $.fs.write(`${dir}/.stratum/st-typed.json`, JSON.stringify(stamp) + "\n");
          break;
        }
        const up = dir.replace(/[\\/][^\\/]*$/, "");
        if (up === dir || (await $.fs.exists(`${dir}/.git`))) break;
        dir = up;
      }
    } catch {}
    return next(e);
  });
}
