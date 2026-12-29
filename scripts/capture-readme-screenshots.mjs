#!/usr/bin/env node
/**
 * Deterministic Marketing Screenshot Capture for BizApps Tasks & Meetings (`README.md` & `docs/SHOWCASE_GUIDE.md`)
 *
 * Drives `playwright-cli` at 1440x900 HiDPI (@2x) against a live seeded More Cheese (ICF)
 * MJExplorer instance, asserts 0 console errors on every shot, optimizes PNGs (< 500KB),
 * and writes curated screenshots to `docs/images/readme/`.
 *
 * Usage:
 *   pnpm run screenshots:refresh
 *   node scripts/capture-readme-screenshots.mjs --url http://localhost:4205 --only 1,3,6
 */
import { execFileSync, spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { homedir, tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

const args = process.argv.slice(2);
const argVal = (flag, fallback = null) => {
    const idx = args.indexOf(flag);
    return idx >= 0 && idx + 1 < args.length ? args[idx + 1] : fallback;
};

const BASE_URL = argVal('--url', 'http://localhost:4205').replace(/\/$/, '');
const OUT_DIR = resolve(argVal('--out', 'docs/images/readme'));
const MIRROR_DIR = argVal('--mirror') ? resolve(argVal('--mirror')) : null;
const SESSION = argVal('--session', 'pod1-pw');
const SKIP_CHAT_LLM = args.includes('--skip-chat') || args.includes('--skip-chat-llm');
const ONLY_SHOTS = argVal('--only')
    ? new Set(argVal('--only').split(',').map((s) => Number(s.trim())).filter(Boolean))
    : null;
const shouldRun = (n) => !ONLY_SHOTS || ONLY_SHOTS.has(n);
const WORK_DIR = join(tmpdir(), `pw-tasks-work-${process.pid}`);

mkdirSync(OUT_DIR, { recursive: true });
mkdirSync(WORK_DIR, { recursive: true });
if (MIRROR_DIR) mkdirSync(MIRROR_DIR, { recursive: true });

function resolvePlaywrightCli() {
    const which = spawnSync('which', ['playwright-cli'], { encoding: 'utf8' });
    if (which.status === 0 && which.stdout.trim()) return which.stdout.trim();
    const nvmDir = join(homedir(), '.nvm', 'versions', 'node');
    if (existsSync(nvmDir)) {
        for (const ver of readdirSync(nvmDir).sort().reverse()) {
            const candidate = join(nvmDir, ver, 'bin', 'playwright-cli');
            if (existsSync(candidate)) return candidate;
        }
    }
    throw new Error('playwright-cli not found in PATH or ~/.nvm. Install via: npm i -g @playwright/cli');
}

const PW = resolvePlaywrightCli();

function pw(...cmdArgs) {
    return execFileSync(PW, [`-s=${SESSION}`, ...cmdArgs], {
        cwd: WORK_DIR,
        encoding: 'utf8',
        stdio: ['ignore', 'pipe', 'pipe'],
        timeout: 120_000,
    });
}

function assertZeroConsoleErrors(label) {
    const out = pw('console', 'error');
    const m = out.match(/Returning (\d+) messages for level "error"/);
    const count = m ? Number(m[1]) : 0;
    if (count > 0) throw new Error(`[${label}] Expected 0 console errors, found ${count}:\n${out}`);
}

async function optimizePng(filePath) {
    const maxBytes = 490 * 1024;
    let size = statSync(filePath).size;
    if (size <= maxBytes) return size;
    try {
        const req = createRequire(import.meta.url);
        let sharp;
        try { sharp = req('sharp'); } catch { sharp = req(resolve(process.cwd(), '../node_modules/sharp')); }
        const buf = await sharp(filePath).resize({ width: 2160, withoutEnlargement: true }).png({ compressionLevel: 9, palette: true, quality: 90, effort: 8 }).toBuffer();
        if (buf.length < size) { writeFileSync(filePath, buf); size = buf.length; }
        if (size > maxBytes) {
            const buf2 = await sharp(filePath).resize({ width: 1440, withoutEnlargement: true }).png({ compressionLevel: 9, palette: true, quality: 88, effort: 8 }).toBuffer();
            writeFileSync(filePath, buf2); size = buf2.length;
        }
    } catch {
        if (process.platform === 'darwin') {
            spawnSync('sips', ['--resampleWidth', '1440', filePath], { stdio: 'ignore' });
            size = statSync(filePath).size;
        }
    }
    return size;
}

const configPath = join(WORK_DIR, 'pw-config.json');
writeFileSync(configPath, JSON.stringify({ browser: { contextOptions: { viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2 } } }));

const shots = [];
async function recordShot(filename, description) {
    const outPath = join(OUT_DIR, filename);
    const bytes = await optimizePng(outPath);
    if (MIRROR_DIR) copyFileSync(outPath, join(MIRROR_DIR, filename));
    const kb = Math.round(bytes / 1024);
    shots.push({ filename, description, kb });
    console.log(`  ✔ ${filename} (${kb} KB) — ${description}`);
}

async function main() {
    console.log(`\n=== BizApps Tasks & Meetings README Screenshot Capture (${BASE_URL}) ===`);
    console.log(`Output: ${OUT_DIR}${MIRROR_DIR ? `  (mirror: ${MIRROR_DIR})` : ''}\n`);

    try {
        try { pw('close'); } catch { /* ignore */ }

        // Open Tasks app (/app/tasks)
        pw('open', `${BASE_URL}/app/tasks`, `--config=${configPath}`);

        // 1. My Work Dashboard
        if (shouldRun(1)) {
            pw('run-code', `async page => {
                await page.waitForFunction(() => {
                    const txt = document.body.innerText || '';
                    return !txt.includes('Loading workspace') && (txt.includes('World Cheese Championship') || txt.includes('My Work'));
                }, undefined, { timeout: 35000 }).catch(() => {});
                await page.waitForTimeout(4000);
                await page.screenshot({ path: '${join(OUT_DIR, '01-tasks-my-work-dashboard.png')}', scale: 'device', type: 'png' });
            }`);
            assertZeroConsoleErrors('01-tasks-my-work-dashboard');
            await recordShot('01-tasks-my-work-dashboard.png', 'My Work Dashboard — Claire Dubois Personal Deliverables, Deadlines & Priorities');
        } else {
            pw('run-code', `async page => {
                await page.waitForFunction(() => !(document.body.innerText || '').includes('Loading workspace'), undefined, { timeout: 35000 }).catch(() => {});
                await page.waitForTimeout(3000);
            }`);
        }

        // 2. All Work — Multi-Level WBS Hierarchy
        if (shouldRun(2)) {
            pw('run-code', `async page => {
                const nav = page.locator('[data-testid="nav-item-All Work"], header button, header a, nav button, nav a').filter({ hasText: /All Work/i }).first();
                if (await nav.isVisible().catch(() => false)) {
                    await nav.click();
                    await page.waitForTimeout(4000);
                }
                const expandBtn = page.locator('button').filter({ hasText: /Expand All/i }).first();
                if (await expandBtn.isVisible().catch(() => false)) {
                    await expandBtn.click().catch(() => {});
                    await page.waitForTimeout(1500);
                }
                await page.screenshot({ path: '${join(OUT_DIR, '02-tasks-all-work-wbs-hierarchy.png')}', scale: 'device', type: 'png' });
            }`);
            assertZeroConsoleErrors('02-tasks-all-work-wbs-hierarchy');
            await recordShot('02-tasks-all-work-wbs-hierarchy.png', 'All Work WBS Hierarchy — World Cheese Championship & ICF-STD-202 Programs');
        }

        // 3. Approvals Inbox
        if (shouldRun(3)) {
            pw('run-code', `async page => {
                let nav = page.locator('[data-testid="nav-item-Approvals"], header button, header a, nav button, nav a').filter({ hasText: /^\\s*Approvals\\s*$/i }).first();
                if (!(await nav.isVisible().catch(() => false))) {
                    const moreEl = page.getByText(/More/i).first();
                    if (await moreEl.isVisible().catch(() => false)) {
                        await moreEl.click();
                        await page.waitForTimeout(800);
                    }
                    nav = page.getByText('Approvals', { exact: true }).first();
                }
                if (await nav.isVisible().catch(() => false)) {
                    await nav.click();
                    await page.waitForTimeout(3500);
                }
                await page.screenshot({ path: '${join(OUT_DIR, '03-tasks-approvals-inbox.png')}', scale: 'device', type: 'png' });
            }`);
            assertZeroConsoleErrors('03-tasks-approvals-inbox');
            await recordShot('03-tasks-approvals-inbox.png', 'Approvals Inbox — Executive Grant & Logistics Decisions with No-Self-Approval Guard');
        }

        // 4. My Time Tracking
        if (shouldRun(4)) {
            pw('run-code', `async page => {
                let nav = page.locator('[data-testid="nav-item-My Time"], header button, header a, nav button, nav a').filter({ hasText: /My Time/i }).first();
                if (!(await nav.isVisible().catch(() => false))) {
                    const moreEl = page.getByText(/More/i).first();
                    if (await moreEl.isVisible().catch(() => false)) {
                        await moreEl.click();
                        await page.waitForTimeout(800);
                    }
                    nav = page.getByText('My Time', { exact: true }).first();
                }
                if (await nav.isVisible().catch(() => false)) {
                    await nav.click();
                    await page.waitForTimeout(3500);
                }
                await page.screenshot({ path: '${join(OUT_DIR, '04-tasks-my-time-tracking.png')}', scale: 'device', type: 'png' });
            }`);
            assertZeroConsoleErrors('04-tasks-my-time-tracking');
            await recordShot('04-tasks-my-time-tracking.png', 'My Time — Weekly Billable & Internal Effort Tracking for ICF Operations');
        }

        // 5. Reusable Workflow Templates
        if (shouldRun(5)) {
            pw('run-code', `async page => {
                let nav = page.locator('[data-testid="nav-item-Templates"], header button, header a, nav button, nav a').filter({ hasText: /Templates/i }).first();
                if (!(await nav.isVisible().catch(() => false))) {
                    const moreEl = page.getByText(/More/i).first();
                    if (await moreEl.isVisible().catch(() => false)) {
                        await moreEl.click();
                        await page.waitForTimeout(800);
                    }
                    nav = page.getByText('Templates', { exact: true }).first();
                }
                if (await nav.isVisible().catch(() => false)) {
                    await nav.click();
                    await page.waitForTimeout(3500);
                }
                await page.screenshot({ path: '${join(OUT_DIR, '05-tasks-workflow-templates.png')}', scale: 'device', type: 'png' });
            }`);
            assertZeroConsoleErrors('05-tasks-workflow-templates');
            await recordShot('05-tasks-workflow-templates.png', 'Workflow Templates — Reusable Standards Publication & Cave Accreditation Playbooks');
        }

        // 6. Meetings & Agendas Hub (/app/meetings)
        if (shouldRun(6)) {
            pw('goto', `${BASE_URL}/app/meetings`);
            pw('run-code', `async page => {
                await page.waitForFunction(() => {
                    const txt = document.body.innerText || '';
                    return !txt.includes('Loading workspace') && (txt.includes('Executive Board') || txt.includes('Meetings'));
                }, undefined, { timeout: 35000 }).catch(() => {});
                await page.waitForTimeout(3500);
                const mRow = page.getByText('ICF Q4 Executive Board & Standards Review', { exact: false }).first();
                if (await mRow.isVisible().catch(() => false)) {
                    await mRow.click();
                    await page.waitForTimeout(3500);
                }
                await page.screenshot({ path: '${join(OUT_DIR, '06-meetings-and-agendas-hub.png')}', scale: 'device', type: 'png' });
            }`);
            assertZeroConsoleErrors('06-meetings-and-agendas-hub');
            await recordShot('06-meetings-and-agendas-hub.png', 'Meetings & Agendas — ICF Q4 Executive Board Review with Structured Agenda & Attendees');
        }

        // 7. Chief of Staff AI Tasks & Meetings Copilot (/app/chat)
        if (!SKIP_CHAT_LLM && shouldRun(7)) {
            pw('goto', `${BASE_URL}/app/chat`);
            pw('run-code', `async page => {
                await page.waitForFunction(() => !(document.body.innerText || '').includes('Loading workspace'), undefined, { timeout: 30000 }).catch(() => {});
                await page.waitForTimeout(3500);
                const newBtn = page.locator('button[title*="New"], button:has-text("New Chat"), button:has(i.fa-plus)').first();
                if (await newBtn.isVisible().catch(() => false)) {
                    await newBtn.click().catch(() => {});
                    await page.waitForTimeout(1500);
                }
                const hasGrounded = () => {
                    const txt = document.body.innerText || '';
                    const working = txt.includes('The agent is working') || txt.includes('thinking through');
                    const facts = txt.includes('Championship') && (txt.includes('Executive Board') || txt.includes('Gruy'));
                    return !working && facts && txt.length > 400;
                };
                const textarea = page.locator('textarea, [contenteditable="true"]').first();
                if (await textarea.isVisible().catch(() => false)) {
                    await textarea.click();
                    await textarea.fill('Using your Tasks and Meetings skills, list my open ICF approval requests and upcoming meetings, plus the current status of the 2026 World Cheese Championship program. Do not modify any records.');
                    await page.waitForTimeout(400);
                    await textarea.press('Control+Enter').catch(() => {});
                    await page.waitForTimeout(300);
                    const val = await textarea.inputValue().catch(() => '');
                    if (val.length > 10) await textarea.press('Enter');
                    await page.waitForTimeout(4000);
                    await page.waitForFunction(hasGrounded, undefined, { timeout: 110000 }).catch(() => {});
                    await page.waitForTimeout(2500);
                }
                await page.evaluate(() => {
                    document.querySelectorAll('.messages-container, .chat-messages, [class*="message-list"], main').forEach((el) => {
                        if (el.scrollHeight > el.clientHeight) el.scrollTop = 0;
                    });
                });
                await page.waitForTimeout(800);
                await page.screenshot({ path: '${join(OUT_DIR, '07-chief-of-staff-tasks-copilot.png')}', scale: 'device', type: 'png' });
            }`);
            assertZeroConsoleErrors('07-chief-of-staff-tasks-copilot');
            await recordShot('07-chief-of-staff-tasks-copilot.png', 'Chief of Staff AI Tasks & Meetings Copilot — Live Grounded ICF Operations Briefing');
        }

        console.log(`\nPASS — Captured ${shots.length} marketing screenshots (0 console errors).\n`);
    } finally {
        try { pw('close'); } catch { /* ignore */ }
    }
}

main().catch((err) => {
    console.error('[screenshots:refresh] FAILED:', err);
    process.exit(1);
});
