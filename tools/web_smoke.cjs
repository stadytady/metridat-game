// Exercise the exported WASM, including the end of the actual menu animation.
const { chromium } = require("playwright-core");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { once } = require("node:events");

const root = path.resolve(process.argv[2] || "build/site/play");
const types = {
  ".wasm": "application/wasm", ".js": "text/javascript", ".html": "text/html",
  ".png": "image/png", ".pck": "application/octet-stream",
};
const server = http.createServer((req, res) => {
  const file = req.url === "/" ? "index.html" : req.url.slice(1);
  const source = path.join(root, file);
  if (!/^index[.][\w.]+$/.test(file) || !fs.existsSync(source)) {
    res.writeHead(404).end();
    return;
  }
  res.writeHead(200, {
    "Content-Type": types[path.extname(file)] || "application/octet-stream",
    "Content-Length": fs.statSync(source).size,
  });
  fs.createReadStream(source).pipe(res);
});

async function smoke() {
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  let browser;
  try {
    browser = await chromium.launch({
      channel: "chrome",
      args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"],
    });
    const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
    const errors = [];
    page.on("pageerror", error => errors.push(error.message));
    page.on("console", msg => {
      if (!msg.text().includes("AudioContext was not allowed")) console.log(msg.text());
      if (/SCRIPT ERROR|Parse Error/.test(msg.text())) errors.push(msg.text());
    });
    console.time("Web title");
    await Promise.all([
      page.waitForEvent("console", {
        predicate: msg => msg.text().includes("PANTICAPAEUM_TITLE_READY"),
        timeout: 150000,
      }),
      page.goto("http://127.0.0.1:" + server.address().port + "/"),
    ]);
    console.timeEnd("Web title");
    await page.screenshot({ path: "build/web-title.png" });
    if (errors.length) throw new Error(errors.join("\n"));
  } finally {
    server.close();
    if (browser) await browser.close();
  }
}

smoke().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
