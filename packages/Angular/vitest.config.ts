import { existsSync, readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { defineConfig, type Plugin } from 'vitest/config';

function inlineAngularResourcesPlugin(): Plugin {
  return {
    name: 'inline-angular-resources',
    transform(code, id) {
      if (!id.includes('/packages/Angular/src/') || !id.endsWith('.ts') || id.endsWith('.spec.ts') || id.endsWith('.test.ts')) {
        return null;
      }
      if (!code.includes('templateUrl') && !code.includes('styleUrls') && !code.includes('styleUrl')) {
        return null;
      }
      const dir = dirname(id);
      let next = code.replace(/templateUrl:\s*['"]([^'"]+)['"]/g, (match, relPath: string) => {
        const abs = resolve(dir, relPath);
        if (!existsSync(abs)) return match;
        return `template: ${JSON.stringify(readFileSync(abs, 'utf8'))}`;
      });
      next = next.replace(/styleUrls:\s*\[([^\]]+)\]/g, (_match, inner: string) => {
        const cssStrings: string[] = [];
        for (const m of inner.matchAll(/['"]([^'"]+)['"]/g)) {
          const abs = resolve(dir, m[1]);
          if (existsSync(abs)) {
            cssStrings.push(JSON.stringify(readFileSync(abs, 'utf8')));
          }
        }
        return `styles: [${cssStrings.join(', ')}]`;
      });
      next = next.replace(/styleUrl:\s*['"]([^'"]+)['"]/g, (match, relPath: string) => {
        const abs = resolve(dir, relPath);
        if (!existsSync(abs)) return match;
        return `styles: [${JSON.stringify(readFileSync(abs, 'utf8'))}]`;
      });
      return { code: next, map: null };
    },
  };
}

export default defineConfig({
  plugins: [inlineAngularResourcesPlugin()],
  test: {
    environment: 'node',
    include: ['src/**/__tests__/**/*.test.ts', 'src/lib/form-panels/**/*.spec.ts'],
  },
});
