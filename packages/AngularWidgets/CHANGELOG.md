# @mj-biz-apps/tasks-ng-widgets

## 1.16.0

### Minor Changes

- 4643986: Golden Hybrid Tasks UX redesign with canonical Organization scoping (`OrganizationID` on aggregate roots `Task`, `TaskCategory`, `TaskTemplate` + server parent-org inheritance in `TaskEntityServer`), unified Assignee / Due Date / Organization filters and indicators across Tree List, Smart Board (including Group by Organization / Company), and Gantt Timeline (`Assignee` & `Organization` columns), and authoritative server-side Remotable Operations (`BizAppsTasks.BulkUpdateTasks` for Asana-grade multi-field bulk editing and `BizAppsTasks.InstantiateTemplate` for hierarchical playbook launch).

### Patch Changes

- Updated dependencies [5692b84]
- Updated dependencies [f0c1dca]
- Updated dependencies [349608c]
- Updated dependencies [271f2b5]
- Updated dependencies [df007b1]
- Updated dependencies [fcce69d]
- Updated dependencies [4643986]
- Updated dependencies [0aae668]
- Updated dependencies [271f2b5]
  - @mj-biz-apps/tasks-core@1.16.0
  - @mj-biz-apps/tasks-entities@1.16.0

## 1.15.0

### Patch Changes

- Updated dependencies [01c8fdd]
  - @mj-biz-apps/tasks-entities@1.15.0
  - @mj-biz-apps/tasks-core@1.15.0

## 1.14.0

### Minor Changes

- 6e78703: Meetings T2, T3, and Video Conferencing: adds `MeetingNotesService` (`draftFromTranscript`, `acceptProposedTask`, `dismissProposedTask`) and `MeetingAgendaService.draftAgenda` backed by seeded `Tasks: Meeting Notes from Transcript` and `Tasks: Draft Meeting Agenda` AI prompts, `ZoomVideoProvider` (`VideoProviderBase` Server-to-Server OAuth via `CredentialEngine`), and `MeetingCalendarSyncService` / `MeetingCalendarEventLinkHandler` for `MJ: Calendar Event Links` synchronization.
- b816574: The Meetings app's screens (T4 of the meetings plan). A new widgets package, `@mj-biz-apps/tasks-ng-widgets`, holds the presentational pieces any host can place: the meeting list grouped by day, the meeting card and header, status and response chips, the attendee response control, the people, agenda, notes, follow-ups and links sections, the live meeting view with the item clock, the series editor with its rule in words, and the new meeting form. `@mj-biz-apps/tasks-ng` adds the three resources the Meetings application's navigation names (My meetings, Meetings, Series), the meeting page's hero panel with the organizer's actions and the live meeting, the section panels that stand in for the generated related-entity grids on the Meetings and Meeting Series forms, and the data layer that reads and changes meetings over the MJ provider. `tasks-core` reads rrule in a way that works both in Node and in a browser bundle.

### Patch Changes

- Updated dependencies [2c415bc]
- Updated dependencies [934d7bb]
- Updated dependencies [6e78703]
- Updated dependencies [b816574]
  - @mj-biz-apps/tasks-entities@1.14.0
  - @mj-biz-apps/tasks-core@1.14.0
