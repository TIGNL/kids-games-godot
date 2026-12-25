// اختبار دخان للنسخة الويب: الصفحة تقلع ويظهر الـcanvas بلا أخطاء JavaScript أو فشل طلبات.
// التشغيل: WEB_URL=... SHOTS_DIR=shots node tests/web/smoke.mjs

import { chromium } from "playwright";
import fs from "node:fs";
import path from "node:path";

const url = process.env.WEB_URL || "https://tignl.github.io/kids-games-godot/";
const shots = process.env.SHOTS_DIR || "shots";
fs.mkdirSync(shots, { recursive: true });

const log = [];
function push(line) {
  log.push(line);
  console.log(line);
}

const browser = await chromium.launch();
const context = await browser.newContext({ viewport: { width: 640, height: 360 } });
// تسجيل الخطوات عند الفشل بلا لقطات صور (اللقطة الوحيدة هي 99_failure.png)
await context.tracing.start({ screenshots: false, snapshots: true });
const page = await context.newPage();

let engine_booted = false;
page.on("console", (m) => {
  const text = m.text();
  if (text.includes("Godot Engine")) engine_booted = true;
  push(`[console:${m.type()}] ${text}`);
});
page.on("pageerror", (e) => push(`[pageerror] ${e.message}`));
page.on("requestfailed", (r) =>
  push(`[requestfailed] ${r.url()} ${r.failure()?.errorText ?? ""}`),
);

let failed = false;
try {
  push(`open ${url}`);
  await page.goto(url, { waitUntil: "load", timeout: 60000 });
  await page.waitForSelector("canvas", { timeout: 60000 });
  push("canvas found");
  try {
    const res = await page.request.get(new URL("version.json", url).href);
    if (res.ok()) {
      const v = await res.json();
      push(`web version: ${v.name} (code ${v.code})`);
    }
  } catch {
    push("web version: unavailable");
  }
  const box = await page.locator("canvas").first().boundingBox();
  if (box) push(`canvas box: ${Math.round(box.width)}x${Math.round(box.height)}`);

  // إقلاع المحرك: أول سطر Godot في console أو انقضاء المهلة
  const deadline = Date.now() + 60000;
  while (!engine_booted && Date.now() < deadline) {
    await page.waitForTimeout(300);
  }
  if (!engine_booted) throw new Error("engine did not boot (no Godot banner in console)");
  push("engine booted");

  // شاشة التحميل تختفي (إن وجدت في قالب التصدير)
  try {
    await page.waitForFunction(
      () => {
        const s = document.getElementById("status");
        return !s || getComputedStyle(s).display === "none" || s.textContent.trim() === "";
      },
      { timeout: 30000 },
    );
    push("loading overlay gone");
  } catch {
    push("loading overlay state unknown, continuing");
  }
  await page.waitForTimeout(1500);
} catch (e) {
  failed = true;
  push(`[failure] ${e?.message ?? e}`);
  try {
    await page.screenshot({ path: path.join(shots, "99_failure.png") });
  } catch {
    // الصفحة نفسها قد تكون سقطت
  }
}

// أخطاء JavaScript الحقيقية أو فشل الطلبات يفشل الاختبار؛ رسائل Godot التحذيرية تُسجَّل فقط
const hardErrors = log.filter(
  (l) =>
    l.startsWith("[pageerror]") ||
    l.startsWith("[requestfailed]") ||
    l.includes("Uncaught"),
);
if (hardErrors.length > 0) failed = true;

fs.writeFileSync(path.join(shots, "console.log"), `${log.join("\n")}\n`);

if (failed) {
  try {
    await context.tracing.stop({ path: path.join(shots, "trace.zip") });
  } catch {
    // لا trace إن كان السياق قد انهار
  }
} else {
  await context.tracing.stop();
}
await browser.close();
push(failed ? "RESULT: FAIL" : "RESULT: PASS");
process.exit(failed ? 1 : 0);
