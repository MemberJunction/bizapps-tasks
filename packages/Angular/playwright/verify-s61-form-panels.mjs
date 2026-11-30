import { existsSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = resolve(HERE, '..', '..', '..');
const WORKSPACE_ROOT = resolve(REPO_ROOT, '..', '..');
const require = createRequire(import.meta.url);

function resolveFromWorkspace(specifier) {
    const candidates = [
        REPO_ROOT,
        resolve(REPO_ROOT, 'packages/Angular'),
        WORKSPACE_ROOT,
        resolve(WORKSPACE_ROOT, 'node_modules/.pnpm/node_modules'),
    ];
    return require.resolve(specifier, { paths: candidates });
}

function loadFontAwesomeCss() {
    const faCssPath = resolveFromWorkspace('@fortawesome/fontawesome-free/css/all.min.css');
    const faWoff2Path = resolve(dirname(faCssPath), '../webfonts/fa-solid-900.woff2');
    const faWoff2 = readFileSync(faWoff2Path).toString('base64');
    return readFileSync(faCssPath, 'utf8')
        .replace(/url\(\.\.\/webfonts\/fa-solid-900\.woff2\)/g, `url(data:font/woff2;base64,${faWoff2})`)
        .replace(/,url\(\.\.\/webfonts\/[^)]+\)\s*format\([^)]+\)/g, '')
        .replace(/url\(\.\.\/webfonts\/[^)]+\)/g, `url(data:font/woff2;base64,${faWoff2})`);
}

function extractInlineStyles(relPath, hostReplacementClass) {
    const absPath = resolve(REPO_ROOT, relPath);
    const source = readFileSync(absPath, 'utf8');
    const match = source.match(/styles:\s*\[`([\s\S]*?)`\]/);
    if (!match) {
        return '';
    }
    return match[1]
        .replace(/:host\s*::ng-deep\s*/g, `.${hostReplacementClass} `)
        .replace(/:host\b/g, `.${hostReplacementClass}`);
}

function readCssFile(relPath) {
    return readFileSync(resolve(REPO_ROOT, relPath), 'utf8').replace(/:host\s*::ng-deep\s*/g, '');
}

function cssVarsAttr(vars) {
    const entries = Object.entries(vars);
    if (entries.length === 0) return '';
    return entries.map(([k, v]) => `${k}: ${v}`).join('; ');
}

function baseCssVars(theme = 'light') {
    const isDark = theme === 'dark';
    return `
  :root {
    color-scheme: ${theme};
    --mj-font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    --mj-font-family-mono: ui-monospace, SFMono-Regular, Menlo, monospace;
    --mj-text-xs: 12px;
    --mj-text-sm: 14px;
    --mj-text-base: 16px;
    --mj-text-lg: 18px;
    --mj-font-medium: 500;
    --mj-font-semibold: 600;
    --mj-font-bold: 700;
    --mj-space-0: 0px;
    --mj-space-0-5: 2px;
    --mj-space-1: 4px;
    --mj-space-1-5: 6px;
    --mj-space-2: 8px;
    --mj-space-2-5: 10px;
    --mj-space-3: 12px;
    --mj-space-4: 16px;
    --mj-space-5: 20px;
    --mj-space-6: 24px;
    --mj-radius-sm: 4px;
    --mj-radius-md: 8px;
    --mj-radius-lg: 10px;
    --mj-radius-full: 9999px;
    --mj-radius-pill: 9999px;
    --mj-radius-surface: 10px;
    --mj-radius-control: 6px;
    --mj-bg-page: ${isDark ? '#0f172a' : '#f8fafc'};
    --mj-bg-surface: ${isDark ? '#1e293b' : '#ffffff'};
    --mj-bg-surface-card: ${isDark ? '#1e293b' : '#ffffff'};
    --mj-bg-surface-elevated: ${isDark ? '#1e293b' : '#ffffff'};
    --mj-bg-surface-sunken: ${isDark ? '#0f172a' : '#f1f5f9'};
    --mj-bg-surface-hover: ${isDark ? '#334155' : '#f8fafc'};
    --mj-border-default: ${isDark ? '#334155' : '#cbd5e1'};
    --mj-border-subtle: ${isDark ? '#1e293b' : '#e2e8f0'};
    --mj-text-primary: ${isDark ? '#f8fafc' : '#0f172a'};
    --mj-text-secondary: ${isDark ? '#cbd5e1' : '#475569'};
    --mj-text-muted: ${isDark ? '#94a3b8' : '#64748b'};
    --mj-text-disabled: ${isDark ? '#64748b' : '#94a3b8'};
    --mj-text-link: ${isDark ? '#60a5fa' : '#2563eb'};
    --mj-brand-primary: ${isDark ? '#3b82f6' : '#2563eb'};
    --mj-status-info-bg: ${isDark ? '#1e3a8a' : '#dbeafe'};
    --mj-status-info-text: ${isDark ? '#93c5fd' : '#1d4ed8'};
    --mj-status-success-bg: ${isDark ? '#064e3b' : '#dcfce7'};
    --mj-status-success-text: ${isDark ? '#6ee7b7' : '#15803d'};
    --mj-status-warning-bg: ${isDark ? '#78350f' : '#fef3c7'};
    --mj-status-warning-text: ${isDark ? '#fcd34d' : '#b45309'};
    --mj-status-warning: #f59e0b;
    --mj-status-error-bg: ${isDark ? '#7f1d1d' : '#fee2e2'};
    --mj-status-error-text: ${isDark ? '#fca5a5' : '#b91c1c'};
    --mj-shadow-sm: 0 1px 2px rgba(15, 23, 42, 0.06);
    --mj-shadow-none: none;
  }
  * { box-sizing: border-box; }
  body {
    margin: 0;
    padding: 24px;
    background: var(--mj-bg-page);
    color: var(--mj-text-primary);
    font-family: var(--mj-font-family);
  }
  .s61-harness-shell {
    max-width: 920px;
    margin: 0 auto;
    display: flex;
    flex-direction: column;
    gap: 20px;
  }
  .s61-section-heading {
    margin: 0 0 8px;
    font-size: 11px;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.06em;
    color: var(--mj-text-muted);
  }
  .mjt-ring-placeholder {
    width: 38px;
    height: 38px;
    border-radius: 9999px;
    border: 3px solid var(--mj-brand-primary);
    display: inline-flex;
    align-items: center;
    justify-content: center;
    color: var(--mj-brand-primary);
    flex-shrink: 0;
  }
  .mjt-collapsible-stub {
    border: 1px solid var(--mj-border-default);
    border-radius: var(--mj-radius-lg);
    background: var(--mj-bg-surface);
    padding: var(--mj-space-4);
  }
  .mjt-collapsible-stub__title {
    display: flex;
    align-items: center;
    gap: 8px;
    font-size: var(--mj-text-base);
    font-weight: var(--mj-font-semibold);
    margin: 0 0 10px;
    color: var(--mj-text-primary);
  }
`;
}

function buildBaselineHtml(theme) {
    const faCss = loadFontAwesomeCss();
    const taskFormCss = readCssFile('packages/Angular/src/lib/form-panels/task-form.css');
    const riskCss = extractInlineStyles('packages/Angular/src/lib/form-panels/task-risk-assessment.panel.ts', 'mjt-risk-panel-host');
    const workReportCss = extractInlineStyles('packages/Angular/src/lib/form-panels/work-report-artifact.panel.ts', 'mjt-doc-panel-host');
    const seriesCss = `.rule { font-size: 13px; color: var(--mj-text-muted); margin: 4px 0 10px; }`;

    return `<!doctype html>
<html lang="en" data-theme="${theme}">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>BizApps Tasks Form Panels — Baseline (${theme})</title>
<style>${faCss}</style>
<style>${baseCssVars(theme)}</style>
<style>${taskFormCss}</style>
<style>${riskCss}</style>
<style>${workReportCss}</style>
<style>${seriesCss}</style>
</head>
<body>
<main class="s61-harness-shell">
  <section data-panel="task-header">
    <h2 class="s61-section-heading">TaskHeaderPanel</h2>
    <div class="mjt-hero" data-testid="panel-task-header">
      <div class="mjt-hero__crumb">
        <span class="mjt-crumb-link"><i class="fa-solid fa-folder-open" aria-hidden="true"></i> Q4 Release Epic</span>
        <i class="fa-solid fa-chevron-right mjt-crumb-sep" aria-hidden="true"></i>
        <span class="mjt-crumb-cur">Ship MJ 6.3 RelatedRecordCollection</span>
      </div>
      <div class="mjt-hero__main-row">
        <div class="mjt-hero__identity">
          <div class="mjt-ring-placeholder" aria-hidden="true"><i class="fa-solid fa-check"></i></div>
          <div class="mjt-hero__copy">
            <div class="mjt-hero__title-row">
              <h1 class="mjt-hero__title">Ship MJ 6.3 RelatedRecordCollection</h1>
              <span class="mjt-chip mjt-chip--info" data-field="status">In Progress</span>
              <span class="mjt-chip mjt-chip--warn" data-field="priority">High</span>
              <span class="mjt-chip" data-field="type">Deliverable</span>
            </div>
            <div class="mjt-hero__meta">
              <span>Organization: <strong><i class="fa-solid fa-building" aria-hidden="true"></i> International Cheese Federation</strong></span>
              <span>&bull;</span>
              <span>Category: <strong>Engineering</strong></span>
              <span>&bull;</span>
              <span>Schedule: <strong>Nov 10, 2026 – Dec 15, 2026</strong></span>
            </div>
          </div>
        </div>
        <button class="mjt-hero__collapse-btn" type="button" title="Collapse details">
          <i class="fa-solid fa-chevron-up" aria-hidden="true"></i>
        </button>
      </div>
      <div class="mjt-hero__links">
        <span class="mjt-hero__links-label">Connected:</span>
        <button type="button" class="mjt-hero__link-chip"><i class="fa-solid fa-link" aria-hidden="true"></i><span>Q4 Release Plan</span></button>
      </div>
      <div class="mjt-hero__expanded">
        <div class="mjt-hero__stats">
          <div class="mjt-stat"><span class="mjt-stat__label">Progress</span><span class="mjt-stat__value mjt-stat__value--accent">65%</span></div>
          <div class="mjt-stat"><span class="mjt-stat__label">Due Date</span><span class="mjt-stat__value">Dec 15, 2026</span></div>
          <div class="mjt-stat"><span class="mjt-stat__label">Estimated Effort</span><span class="mjt-stat__value">12.5h</span></div>
          <div class="mjt-stat"><span class="mjt-stat__label">Actual Logged</span><span class="mjt-stat__value mjt-stat__value--success">9.25h</span></div>
        </div>
      </div>
    </div>
  </section>

  <section data-panel="task-risk-assessment">
    <h2 class="s61-section-heading">TaskRiskAssessmentRisksPanel</h2>
    <div class="mjt-risk-panel-host">
      <section class="mjt-risk-panel" data-testid="panel-task-risk" aria-label="Task Risk Assessment Summary">
        <header class="mjt-risk-panel__header">
          <div class="mjt-risk-panel__title-group">
            <i class="fa-solid fa-shield-halved mjt-risk-panel__icon" aria-hidden="true"></i>
            <h2 class="mjt-risk-panel__title">Risk &amp; Forecast Summary</h2>
          </div>
          <span class="mjt-health-badge" data-health="AtRisk">At Risk</span>
        </header>
        <div class="mjt-risk-panel__metrics">
          <div class="mjt-metric-card"><span class="mjt-metric-card__label">Forecast Completion</span><strong class="mjt-metric-card__value">2026-12-18</strong></div>
          <div class="mjt-metric-card"><span class="mjt-metric-card__label">Forecast Confidence</span><strong class="mjt-metric-card__value">68%</strong></div>
          <div class="mjt-metric-card"><span class="mjt-metric-card__label">ML Breach Probability</span><strong class="mjt-metric-card__value">34.2%</strong></div>
          <div class="mjt-metric-card"><span class="mjt-metric-card__label">AI Run Cost</span><strong class="mjt-metric-card__value">$0.0234</strong></div>
        </div>
        <div class="mjt-risk-panel__list">
          <div class="mjt-risk-panel__list-header">
            <h3 class="mjt-risk-panel__subtitle">Identified Risks (1)</h3>
            <span class="mjt-risk-panel__tokens">1500 in / 420 out tokens</span>
          </div>
          <ul class="mjt-risk-items">
            <li class="mjt-risk-item">
              <div class="mjt-risk-item__top">
                <span class="mjt-risk-item__kind">blocked_dependency</span>
                <span class="mjt-severity-pill" data-severity="high">HIGH</span>
              </div>
              <p class="mjt-risk-item__mitigation">Resolve upstream schema approval to unblock downstream tasks.</p>
              <div class="mjt-risk-item__evidence"><span class="mjt-evidence-chip">task://dep-1</span></div>
            </li>
          </ul>
        </div>
      </section>
    </div>
  </section>

  <section data-panel="work-report-artifact">
    <h2 class="s61-section-heading">WorkReportArtifactPanel</h2>
    <div class="mjt-doc-panel-host">
      <section class="mjt-doc-panel" data-testid="panel-work-report" aria-label="Work Report Document">
        <header class="mjt-doc-panel__header">
          <div class="mjt-doc-panel__title-group">
            <i class="fa-solid fa-file-lines mjt-doc-panel__icon" aria-hidden="true"></i>
            <div>
              <h2 class="mjt-doc-panel__title">Q4 Executive Work Report</h2>
              <p class="mjt-doc-panel__subtitle">Linked MJ Doc · v3</p>
            </div>
          </div>
          <div class="mjt-doc-panel__controls">
            <span class="mjt-doc-badge mjt-doc-badge--artifact"><i class="fa-solid fa-book-open" aria-hidden="true"></i> MJ Doc v3</span>
            <div class="mjt-doc-tabs" role="tablist" aria-label="Work report view mode">
              <button type="button" role="tab" class="mjt-doc-tab mjt-doc-tab--active" aria-selected="true">Published MJ Doc</button>
              <button type="button" role="tab" class="mjt-doc-tab" aria-selected="false">Legacy Summary</button>
            </div>
          </div>
        </header>
        <div class="mjt-doc-panel__body">
          <div class="mjt-doc-markdown">Delivered Q4 schema migration and cross-app verification suite.</div>
        </div>
      </section>
    </div>
  </section>

  <section data-panel="series-occurrences">
    <h2 class="s61-section-heading">SeriesOccurrencesPanel</h2>
    <div class="mjt-collapsible-stub" data-testid="panel-series-occurrences">
      <div class="mjt-collapsible-stub__title"><i class="fa-solid fa-repeat" aria-hidden="true"></i> Meetings in this series</div>
      <div class="rule">Every week on Monday</div>
      <div class="mjt-doc-markdown">No meetings yet — The series makes them once it is saved and active.</div>
    </div>
  </section>
</main>
</body>
</html>`;
}

async function buildAfterHtml(theme) {
    const coreEntryPath = resolveFromWorkspace('@memberjunction/ui-primitives-core/core');
    const primitives = await import(pathToFileURL(coreEntryPath).href);
    const {
        ComputeBadgeProps,
        ComputeCardProps,
        ComputeIconProps,
        ComputeMetricProps,
        ComputeRowProps,
        ComputeStatTileProps,
        ComputeSurfaceProps,
        ResolveIconSvgPaths,
    } = primitives;

    const tokensCss = readFileSync(resolveFromWorkspace('@memberjunction/ui-primitives-core/tokens.css'), 'utf8');
    const primitivesCss = readFileSync(resolveFromWorkspace('@memberjunction/ui-primitives-core/primitives.css'), 'utf8');
    const faCss = loadFontAwesomeCss();
    const taskFormCss = readCssFile('packages/Angular/src/lib/form-panels/task-form.css');
    const riskCss = extractInlineStyles('packages/Angular/src/lib/form-panels/task-risk-assessment.panel.ts', 'mjt-risk-panel-host');
    const workReportCss = extractInlineStyles('packages/Angular/src/lib/form-panels/work-report-artifact.panel.ts', 'mjt-doc-panel-host');
    const seriesCss = extractInlineStyles('packages/Angular/src/lib/form-panels/meeting-sections.panels.ts', 'mjt-series-host');

    const renderIcon = (input, extraClass = '') => {
        const p = ComputeIconProps(input);
        const paths = ResolveIconSvgPaths(p.SafeName).map((d) => `<path d="${d}" />`).join('');
        return `<mj-icon class="${p.ClassName} ${extraClass}" style="${cssVarsAttr(p.CssVars)}" data-icon-name="${p.SafeName}" ${p.AriaHidden ? `aria-hidden="${p.AriaHidden}"` : ''}><svg viewBox="0 0 24 24" aria-hidden="true" focusable="false">${paths}</svg></mj-icon>`;
    };

    const renderBadge = (input, content, extraAttrs = '') => {
        const p = ComputeBadgeProps(input);
        return `<mj-badge class="${p.ClassName}" style="${cssVarsAttr(p.CssVars)}" ${extraAttrs}><span class="mj-badge-label">${content}</span></mj-badge>`;
    };

    const renderMetric = (input, extraClass = '') => {
        const p = ComputeMetricProps(input);
        return `<mj-metric class="${p.ClassName} ${extraClass}" style="${cssVarsAttr(p.CssVars)}"><span class="mj-metric-label">${p.SafeLabel}</span><div class="mj-metric-value"><span>${p.FormattedValue}</span></div></mj-metric>`;
    };

    const renderStatTile = (input, extraClass = '') => {
        const p = ComputeStatTileProps(input);
        return `<mj-stat-tile class="${p.ClassName} ${extraClass}" style="${cssVarsAttr(p.CssVars)}" role="${p.AriaRole}"><div class="mj-stat-tile-metric">${renderMetric({ Label: input.Label, Value: input.Value, Size: input.Size ?? 'xs', Density: 'xs' })}</div></mj-stat-tile>`;
    };

    const bareSurface = ComputeSurfaceProps({ Level: 'bare', Frameless: true, Padding: 'none' });
    const elevatedCard = ComputeCardProps({ Level: 'elevated', Elevation: 'none', Padding: 'md', Gap: 'sm' });
    const rowXs = ComputeRowProps({ Density: 'xs', Interactive: false });

    return `<!doctype html>
<html lang="en" data-theme="${theme}">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>BizApps Tasks Form Panels — Primitives Migrated (${theme})</title>
<style>${faCss}</style>
<style>${tokensCss}</style>
<style>${primitivesCss}</style>
<style>${baseCssVars(theme)}</style>
<style>${taskFormCss}</style>
<style>${riskCss}</style>
<style>${workReportCss}</style>
<style>${seriesCss}</style>
</head>
<body>
<main class="s61-harness-shell">
  <section data-panel="task-header">
    <h2 class="s61-section-heading">TaskHeaderPanel</h2>
    <mj-surface class="${bareSurface.ClassName}" style="${cssVarsAttr(bareSurface.CssVars)}">
      <mj-card class="${elevatedCard.ClassName} mjt-hero" style="${cssVarsAttr(elevatedCard.CssVars)}" data-testid="panel-task-header">
        <div class="mjt-hero__crumb">
          <span class="mjt-crumb-link"><i class="fa-solid fa-folder-open" aria-hidden="true"></i> Q4 Release Epic</span>
          <i class="fa-solid fa-chevron-right mjt-crumb-sep" aria-hidden="true"></i>
          <span class="mjt-crumb-cur">Ship MJ 6.3 RelatedRecordCollection</span>
        </div>
        <div class="mjt-hero__main-row">
          <div class="mjt-hero__identity">
            <div class="mjt-ring-placeholder" aria-hidden="true"><i class="fa-solid fa-check"></i></div>
            <div class="mjt-hero__copy">
              <div class="mjt-hero__title-row">
                <h1 class="mjt-hero__title">Ship MJ 6.3 RelatedRecordCollection</h1>
                ${renderBadge({ Tone: 'info', Variant: 'subtle', Size: 'sm', Pill: true }, 'In Progress', 'data-field="status"')}
                ${renderBadge({ Tone: 'warning', Variant: 'subtle', Size: 'sm', Pill: true }, 'High', 'data-field="priority"')}
                ${renderBadge({ Tone: 'neutral', Variant: 'subtle', Size: 'sm', Pill: true, Interactive: true }, 'Deliverable', 'data-field="type"')}
              </div>
              <div class="mjt-hero__meta">
                <span>Organization: <strong><i class="fa-solid fa-building" aria-hidden="true"></i> International Cheese Federation</strong></span>
                <span>&bull;</span>
                <span>Category: <strong>Engineering</strong></span>
                <span>&bull;</span>
                <span>Schedule: <strong>Nov 10, 2026 – Dec 15, 2026</strong></span>
              </div>
            </div>
          </div>
          <button class="mjt-hero__collapse-btn" type="button" title="Collapse details">
            <i class="fa-solid fa-chevron-up" aria-hidden="true"></i>
          </button>
        </div>
        <div class="mjt-hero__links">
          <span class="mjt-hero__links-label">Connected:</span>
          <button type="button" class="mjt-hero__link-chip"><i class="fa-solid fa-link" aria-hidden="true"></i><span>Q4 Release Plan</span></button>
        </div>
        <div class="mjt-hero__expanded">
          <div class="mjt-hero__stats">
            ${renderMetric({ Label: 'Progress', Value: '65%', Size: 'xs', Density: 'xs' }, 'mjt-stat mjt-stat--accent')}
            ${renderMetric({ Label: 'Due Date', Value: 'Dec 15, 2026', Size: 'xs', Density: 'xs' }, 'mjt-stat')}
            ${renderMetric({ Label: 'Estimated Effort', Value: '12.5h', Size: 'xs', Density: 'xs' }, 'mjt-stat')}
            ${renderMetric({ Label: 'Actual Logged', Value: '9.25h', Size: 'xs', Density: 'xs' }, 'mjt-stat mjt-stat--success')}
          </div>
        </div>
      </mj-card>
    </mj-surface>
  </section>

  <section data-panel="task-risk-assessment">
    <h2 class="s61-section-heading">TaskRiskAssessmentRisksPanel</h2>
    <div class="mjt-risk-panel-host">
      <mj-surface class="${bareSurface.ClassName}" style="${cssVarsAttr(bareSurface.CssVars)}">
        <mj-card class="${elevatedCard.ClassName} mjt-risk-panel" style="${cssVarsAttr(elevatedCard.CssVars)}" data-testid="panel-task-risk" aria-label="Task Risk Assessment Summary">
          <header class="mj-card-header mjt-risk-panel__header">
            <div class="mjt-risk-panel__title-group">
              <i class="fa-solid fa-shield-halved mjt-risk-panel__icon" aria-hidden="true"></i>
              <h2 class="mjt-risk-panel__title">Risk &amp; Forecast Summary</h2>
            </div>
            ${renderBadge({ Tone: 'warning', Variant: 'subtle', Size: 'sm', Pill: true }, 'At Risk', 'data-health="AtRisk"')}
          </header>
          <div class="mj-card-body mjt-risk-panel__body">
            <div class="mjt-risk-panel__metrics">
              ${renderStatTile({ Level: 'sunken', Elevation: 'none', Size: 'xs', Label: 'Forecast Completion', Value: '2026-12-18' }, 'mjt-metric-card')}
              ${renderStatTile({ Level: 'sunken', Elevation: 'none', Size: 'xs', Label: 'Forecast Confidence', Value: '68%' }, 'mjt-metric-card')}
              ${renderStatTile({ Level: 'sunken', Elevation: 'none', Size: 'xs', Label: 'ML Breach Probability', Value: '34.2%' }, 'mjt-metric-card')}
              ${renderStatTile({ Level: 'sunken', Elevation: 'none', Size: 'xs', Label: 'AI Run Cost', Value: '$0.0234' }, 'mjt-metric-card')}
            </div>
            <div class="mjt-risk-panel__list">
              <div class="mjt-risk-panel__list-header">
                <h3 class="mjt-risk-panel__subtitle">Identified Risks (1)</h3>
                <span class="mjt-risk-panel__tokens">1500 in / 420 out tokens</span>
              </div>
              <ul class="mjt-risk-items">
                <li class="mjt-risk-item">
                  <mj-row class="${rowXs.ClassName} mjt-risk-item__row" style="${cssVarsAttr(rowXs.CssVars)}">
                    <span class="mj-row-content mjt-risk-item__kind">blocked_dependency</span>
                    <span class="mj-row-trailing">
                      ${renderBadge({ Tone: 'error', Variant: 'subtle', Size: 'xs', Pill: true }, 'HIGH', 'data-severity="high"')}
                    </span>
                  </mj-row>
                  <p class="mjt-risk-item__mitigation">Resolve upstream schema approval to unblock downstream tasks.</p>
                  <div class="mjt-risk-item__evidence">
                    ${renderBadge({ Tone: 'info', Variant: 'outline', Size: 'xs' }, 'task://dep-1')}
                  </div>
                </li>
              </ul>
            </div>
          </div>
        </mj-card>
      </mj-surface>
    </div>
  </section>

  <section data-panel="work-report-artifact">
    <h2 class="s61-section-heading">WorkReportArtifactPanel</h2>
    <div class="mjt-doc-panel-host">
      <mj-surface class="${bareSurface.ClassName}" style="${cssVarsAttr(bareSurface.CssVars)}">
        <mj-card class="${elevatedCard.ClassName} mjt-doc-panel" style="${cssVarsAttr(elevatedCard.CssVars)}" data-testid="panel-work-report" aria-label="Work Report Document">
          <header class="mj-card-header mjt-doc-panel__header">
            <div class="mjt-doc-panel__title-group">
              <i class="fa-solid fa-file-lines mjt-doc-panel__icon" aria-hidden="true"></i>
              <div>
                <h2 class="mjt-doc-panel__title">Q4 Executive Work Report</h2>
                <p class="mjt-doc-panel__subtitle">Linked MJ Doc · v3</p>
              </div>
            </div>
            <div class="mjt-doc-panel__controls">
              ${renderBadge({ Tone: 'info', Variant: 'subtle', Size: 'sm', Pill: true }, 'MJ Doc v3')}
              <div class="mjt-doc-tabs" role="tablist" aria-label="Work report view mode">
                <button type="button" role="tab" class="mjt-doc-tab mjt-doc-tab--active" aria-selected="true">Published MJ Doc</button>
                <button type="button" role="tab" class="mjt-doc-tab" aria-selected="false">Legacy Summary</button>
              </div>
            </div>
          </header>
          <div class="mj-card-body mjt-doc-panel__body">
            <div class="mjt-doc-markdown">Delivered Q4 schema migration and cross-app verification suite.</div>
          </div>
        </mj-card>
      </mj-surface>
    </div>
  </section>

  <section data-panel="series-occurrences">
    <h2 class="s61-section-heading">SeriesOccurrencesPanel</h2>
    <div class="mjt-collapsible-stub" data-testid="panel-series-occurrences">
      <div class="mjt-collapsible-stub__title"><i class="fa-solid fa-repeat" aria-hidden="true"></i> Meetings in this series</div>
      <mj-surface class="${bareSurface.ClassName} mjt-series-surface" style="${cssVarsAttr(bareSurface.CssVars)}">
        <mj-row class="${rowXs.ClassName} mjt-series-rule-row" style="${cssVarsAttr(rowXs.CssVars)}">
          <span class="mj-row-content rule">Every week on Monday</span>
        </mj-row>
        <div class="mjt-doc-markdown">No meetings yet — The series makes them once it is saved and active.</div>
      </mj-surface>
    </div>
  </section>
</main>
</body>
</html>`;
}

async function main() {
    const phaseIdx = process.argv.indexOf('--phase');
    const phase = phaseIdx !== -1 && process.argv[phaseIdx + 1] ? process.argv[phaseIdx + 1] : 'after';
    const outDir = resolve(REPO_ROOT, 'docs/screenshots/s6-1');
    mkdirSync(outDir, { recursive: true });

    const playwrightPath = resolveFromWorkspace('playwright');
    const pw = require(playwrightPath);
    const browser = await pw.chromium.launch({ headless: true });

    const results = [];
    try {
        for (const theme of ['light', 'dark']) {
            const page = await browser.newPage({ viewport: { width: 1040, height: 1100 } });
            const pageErrors = [];
            const consoleErrors = [];
            page.on('pageerror', (err) => pageErrors.push(err.message));
            page.on('console', (msg) => {
                if (msg.type() === 'error') {
                    consoleErrors.push(msg.text());
                }
            });

            const html = phase === 'baseline' ? buildBaselineHtml(theme) : await buildAfterHtml(theme);
            await page.setContent(html, { waitUntil: 'load' });
            await page.waitForSelector('[data-testid="panel-task-header"]');
            await page.evaluate(() => Promise.all(document.getAnimations().map((anim) => anim.finished)));

            const snapshot = await page.evaluate(() => {
                const panels = {};
                for (const key of ['task-header', 'task-risk-assessment', 'work-report-artifact', 'series-occurrences']) {
                    const el = document.querySelector(`[data-panel="${key}"]`);
                    const rect = el.getBoundingClientRect();
                    panels[key] = {
                        width: Math.round(rect.width),
                        height: Math.round(rect.height),
                        textTokens: el.innerText.split(/\s+/).filter(Boolean),
                    };
                }
                const brokenImages = Array.from(document.querySelectorAll('img')).filter(
                    (img) => !img.complete || img.naturalWidth === 0,
                ).length;
                return { panels, brokenImages };
            });

            const screenshotFile = `${phase}-${theme}.png`;
            const screenshotAbs = resolve(outDir, screenshotFile);
            await page.screenshot({ path: screenshotAbs, fullPage: true });
            const bytes = statSync(screenshotAbs).size;

            if (pageErrors.length > 0 || consoleErrors.length > 0 || snapshot.brokenImages > 0) {
                throw new Error(JSON.stringify({ phase, theme, pageErrors, consoleErrors, brokenImages: snapshot.brokenImages }));
            }

            results.push({
                phase,
                theme,
                screenshotPath: `docs/screenshots/s6-1/${screenshotFile}`,
                bytes,
                pageErrors: pageErrors.length,
                consoleErrors: consoleErrors.length,
                snapshot,
            });
            await page.close();
        }
    } finally {
        await browser.close();
    }

    if (phase === 'after') {
        const baselineReportPath = resolve(outDir, 'baseline-report.json');
        if (existsSync(baselineReportPath)) {
            const baseline = JSON.parse(readFileSync(baselineReportPath, 'utf8'));
            for (const afterEntry of results) {
                const baseEntry = baseline.find((b) => b.theme === afterEntry.theme);
                if (!baseEntry) continue;
                for (const key of Object.keys(afterEntry.snapshot.panels)) {
                    const basePanel = baseEntry.snapshot.panels[key];
                    const afterPanel = afterEntry.snapshot.panels[key];
                    if (afterPanel.width !== basePanel.width || afterPanel.height !== basePanel.height) {
                        throw new Error(
                            `Geometry drift detected in ${key} (${afterEntry.theme}): baseline=${basePanel.width}x${basePanel.height}px, after=${afterPanel.width}x${afterPanel.height}px`,
                        );
                    }
                    const baseTokens = basePanel.textTokens;
                    const afterTokens = afterPanel.textTokens;
                    if (JSON.stringify(baseTokens) !== JSON.stringify(afterTokens)) {
                        throw new Error(
                            `Text/order drift detected in ${key} (${afterEntry.theme}):\n  baseline: ${JSON.stringify(baseTokens)}\n  after:    ${JSON.stringify(afterTokens)}`,
                        );
                    }
                }
            }
        }
    }

    const reportPath = resolve(outDir, `${phase}-report.json`);
    writeFileSync(reportPath, JSON.stringify(results, null, 2) + '\n', 'utf8');
    console.log(JSON.stringify({ passed: true, phase, reportPath: `docs/screenshots/s6-1/${phase}-report.json`, results }, null, 2));
}

main().catch((err) => {
    console.error(err);
    process.exit(1);
});
