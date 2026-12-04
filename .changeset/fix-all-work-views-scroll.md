---
"@mj-biz-apps/tasks-ng": patch
---

Fix vertical scrolling on the Tasks All Work dashboard across WBS, List, and Board views.

- Wrap the All Work stage inside `<mj-page-body-interior [Padding]="false" [Flex]="ViewMode === 'gantt'">` inside `<mj-left-nav-content>` so `<mj-left-nav-content>`'s `overflow: hidden` rule on direct non-interior children no longer clips WBS, List, or Board views when task rows exceed the viewport.
- Preserve bounded full-height flex fill (`[Flex]="true"` + `.mjt-proj-stage--fill`) for Timeline (Gantt) so its internal vertical and horizontal scrollbars render cleanly without double scrollbars, and allow the mobile milestone stack inside `<bizapps-task-gantt>` to scroll vertically.
