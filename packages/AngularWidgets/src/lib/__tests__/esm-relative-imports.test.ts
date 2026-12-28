import { describe, it, expect } from 'vitest';
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

function walkTsFiles(dir: string): string[] {
    const out: string[] = [];
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
        const full = join(dir, entry.name);
        if (entry.isDirectory()) {
            if (entry.name === '__tests__') continue;
            out.push(...walkTsFiles(full));
        } else if (entry.name.endsWith('.ts')) {
            out.push(full);
        }
    }
    return out;
}

describe('ESM relative imports (#230)', () => {
    it('uses explicit .js extensions on every relative import/export in src', () => {
        const here = dirname(fileURLToPath(import.meta.url));
        const srcRoot = resolve(here, '../..');
        const violations: string[] = [];

        for (const file of walkTsFiles(srcRoot)) {
            const content = readFileSync(file, 'utf8');
            const re = /(?:from\s+|import\s*\(?)(['"])(\.\.?\/[^'"]+)\1/g;
            let match: RegExpExecArray | null;
            while ((match = re.exec(content)) !== null) {
                const spec = match[2];
                if (!/\.(js|mjs|cjs|json|css|scss|html)$/.test(spec)) {
                    violations.push(`${file}: ${spec}`);
                }
            }
        }

        expect(violations).toEqual([]);
    });
});
