// @vitest-environment jsdom
import '@angular/compiler';
import { provideZonelessChangeDetection, type Type } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import * as Widgets from '../widgets';
import { LiveWidgetPart } from '../widgets/live-widget-part';
import { IdFilters } from '../widgets/widget-reader';

const exportsToCheck: object[] = Object.values(Widgets).filter(value => typeof value === 'function');
const parts = exportsToCheck.filter((value): value is Type<LiveWidgetPart<object>> =>
    typeof value === 'function' && value.prototype instanceof LiveWidgetPart);

describe('Standalone widget host states', () => {
    beforeAll(() => TestBed.initTestEnvironment(BrowserTestingModule, platformBrowserTesting()));
    afterEach(() => { TestBed.resetTestingModule(); });

    it('includes all new compiled views', () => {
        expect(parts).toHaveLength(16);
    });

    for (const part of parts) {
        it(part.name + ' renders an accessible error, loading indicator and empty message', () => {
            TestBed.configureTestingModule({ imports: [part], providers: [provideZonelessChangeDetection()] });
            const fixture = TestBed.createComponent(part);
            const host: HTMLElement = fixture.nativeElement;
            const instance = fixture.componentInstance;
            fixture.detectChanges();
            expect(host.querySelector('h3')?.textContent).toBe(instance.WidgetTitle);
            expect(host.querySelector('[role=alert]')?.textContent).toBe('Sign in to load this widget.');
            expect(host.querySelector('button')?.textContent).toContain('Retry');
            instance.ErrorMessage = null;
            instance.IsLoading = true;
            fixture.componentRef.setInput('UserStateScope', 'loading');
            fixture.detectChanges();
            expect(host.querySelector('mj-loading')).toBeTruthy();
            expect(host.querySelector('[role=alert]')).toBeNull();
            instance.IsLoading = false;
            fixture.componentRef.setInput('UserStateScope', 'empty');
            fixture.detectChanges();
            expect(host.querySelector('[role=status]')?.textContent).toBe(instance.EmptyText);
            expect(host.querySelector('mj-loading')).toBeNull();
            host.querySelector<HTMLButtonElement>('[aria-label="Refresh"]')?.click();
            fixture.detectChanges();
            expect(host.querySelector('[role=alert]')).toBeTruthy();
        });
    }

    it('does not widen empty scopes and rejects non-UUID filters', () => {
        expect(IdFilters('ID', [])).toEqual([]);
        expect(() => IdFilters('ID', ['invalid'])).toThrow();
    });
});
