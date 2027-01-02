/**
 * @fileoverview Canonical surrogate-safe `ICalUID` normalization shared across all BizApps Tasks
 * server ingestion, persistence, calendar sync, and cross-app correlation paths.
 *
 * Matches `@mj-biz-apps/common-activity-sync`'s `ICalUIDKey(...)` byte-for-byte across
 * SQL Server and PostgreSQL:
 * - Trims leading/trailing whitespace and lowercases (`RFC 5545` case-insensitive UIDs).
 * - Preserves values `<= 255` UTF-16 code units directly.
 * - For values `> 255` code units, emits `<surrogate-safe head>~sha256:<64-char lowercase hex>`
 *   hashed over UTF-8 bytes (FIPS 180-4 SHA-256), never splitting a UTF-16 surrogate pair and
 *   always fitting within `NVARCHAR(255)` / `VARCHAR(255)`.
 *
 * Implemented with pure TypeScript (zero runtime Node built-in dependency) so it compiles cleanly
 * in `@mj-biz-apps/tasks-entities-server` without requiring `@types/node`.
 *
 * @module @mj-biz-apps/tasks-entities-server
 */

// ProtocolLimit: Meeting.ICalUID & Activity.ICalUID schema width is 255 chars across SQL Server & PostgreSQL.
export const MEETING_ICAL_UID_MAX_LENGTH = 255;
const ICAL_SHA256_MARKER = '~sha256:';

const SHA256_K = new Uint32Array([
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]);

function rotr(x: number, n: number): number {
    return (x >>> n) | (x << (32 - n));
}

function sha256HexUtf8(text: string): string {
    const bytes = new TextEncoder().encode(text);
    const bitLen = bytes.length * 8;
    const paddedLen = Math.ceil((bytes.length + 9) / 64) * 64;
    const padded = new Uint8Array(paddedLen);
    padded.set(bytes);
    padded[bytes.length] = 0x80;
    const view = new DataView(padded.buffer);
    view.setUint32(paddedLen - 8, Math.floor(bitLen / 0x100000000), false);
    view.setUint32(paddedLen - 4, bitLen >>> 0, false);

    let h0 = 0x6a09e667;
    let h1 = 0xbb67ae85;
    let h2 = 0x3c6ef372;
    let h3 = 0xa54ff53a;
    let h4 = 0x510e527f;
    let h5 = 0x9b05688c;
    let h6 = 0x1f83d9ab;
    let h7 = 0x5be0cd19;

    const w = new Uint32Array(SHA256_K.length);
    // ProtocolLimit: FIPS 180-4 SHA-256 processes 512-bit (64-byte / 16-word) blocks over 64 rounds.
    const blockWords = 16;
    const rounds = SHA256_K.length;
    for (let offset = 0; offset < paddedLen; offset += 64) {
        for (let i = 0; i < blockWords; i++) {
            w[i] = view.getUint32(offset + i * 4, false);
        }
        for (let i = blockWords; i < rounds; i++) {
            const s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
            const s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
            w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
        }
        let a = h0;
        let b = h1;
        let c = h2;
        let d = h3;
        let e = h4;
        let f = h5;
        let g = h6;
        let h = h7;
        for (let i = 0; i < rounds; i++) {
            const s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
            const ch = (e & f) ^ (~e & g);
            const t1 = (h + s1 + ch + SHA256_K[i] + w[i]) >>> 0;
            const s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
            const maj = (a & b) ^ (a & c) ^ (b & c);
            const t2 = (s0 + maj) >>> 0;
            h = g;
            g = f;
            f = e;
            e = (d + t1) >>> 0;
            d = c;
            c = b;
            b = a;
            a = (t1 + t2) >>> 0;
        }
        h0 = (h0 + a) >>> 0;
        h1 = (h1 + b) >>> 0;
        h2 = (h2 + c) >>> 0;
        h3 = (h3 + d) >>> 0;
        h4 = (h4 + e) >>> 0;
        h5 = (h5 + f) >>> 0;
        h6 = (h6 + g) >>> 0;
        h7 = (h7 + h) >>> 0;
    }

    return [h0, h1, h2, h3, h4, h5, h6, h7].map((v) => v.toString(16).padStart(8, '0')).join('');
}

function fitSurrogateSafe(text: string, maxLen: number): string {
    if (text.length <= maxLen) return text;
    const cut = text.slice(0, maxLen);
    const last = cut.charCodeAt(cut.length - 1);
    return last >= 0xd800 && last <= 0xdbff ? cut.slice(0, -1) : cut;
}

/**
 * Deterministically normalizes an RFC 5545 iCalendar UID using ASCII-only whitespace trimming
 * (`[ \t\r\n]`) and ASCII-only lowercasing (`A-Z` -> `a-z`) for exact cross-app & cross-dialect
 * parity with `bizapps-common`'s `ICalUIDKey`, using UTF-8 SHA-256 keying and surrogate-safe
 * prefix truncation when > 255 UTF-16 code units (M-05).
 */
export function NormalizeMeetingICalUID(raw: string | null | undefined): string | null {
    if (typeof raw !== 'string') return null;
    const trimmed = raw
        .replace(/^[ \t\r\n]+|[ \t\r\n]+$/g, '')
        .replace(/[A-Z]/g, (c) => c.toLowerCase());
    if (!trimmed) return null;
    if (trimmed.length <= MEETING_ICAL_UID_MAX_LENGTH) return trimmed;
    const digest = sha256HexUtf8(trimmed);
    const maxHead = MEETING_ICAL_UID_MAX_LENGTH - ICAL_SHA256_MARKER.length - digest.length;
    const head = fitSurrogateSafe(trimmed, maxHead);
    return `${head}${ICAL_SHA256_MARKER}${digest}`;
}
