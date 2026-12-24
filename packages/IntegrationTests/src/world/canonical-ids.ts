/**
 * Deterministic hardcoded RFC-4122 v4 UUIDs for every canonical (non-scratch) record
 * seeded or referenced by `task-world` (`LoadWorld`).
 *
 * Keeping every canonical ID hardcoded guarantees:
 * 1. Re-running `task-world` produces identical primary keys across SQL Server, PostgreSQL, and GraphQL.
 * 2. Downstream regression tests (`REG-TASKS-*`) and cross-repo Layer 3 worlds can address
 *    canonical records via `world-manifest.tasks.json` without relying on `NEWID()`.
 *
 * Shipped metadata IDs mirror `metadata/task-types/.task-types.json`,
 * `metadata/task-roles/.task-roles.json`, and `metadata/task-decision-outcomes/.task-decision-outcomes.json`.
 */

export const SHIPPED_TASK_TYPE_IDS: Readonly<Record<string, string>> = {
    GENERAL: 'F7C1E8DE-8DAC-4BF8-943E-3D5A1210BE82',
    ACTION_ITEM: 'EA525DE3-B4A9-471C-AD13-1881E2055121',
    FOLLOW_UP: 'EE1A6B5A-A5AD-4A62-89DB-D16FFD2A415C',
    DELIVERABLE: '3F002EBA-0F6A-4433-BD98-83BC5982E916',
    APPROVAL_REQUEST: '5961EDE5-B996-4083-BE48-64634B4D8D1C',
    PRIORITY_OBJECTIVE: '8D42A1B9-3E71-4C5A-9F20-1B6E8D3A9C01',
    KEY_RESULT: '8D42A1B9-3E71-4C5A-9F20-1B6E8D3A9C02',
    TIMESHEET_APPROVAL: 'A1B2C3D4-4444-4A44-8444-444444444401',
    AGENT_TASK: '665697FE-9B18-4691-B40C-BE849FE60216',
};

export const SHIPPED_TASK_ROLE_IDS: Readonly<Record<string, string>> = {
    Primary: 'E1DFE8EA-3A94-45BC-9E7E-7421CC4E8235',
    Reviewer: 'D682BD3B-213D-4239-9FBA-4E28F60EC763',
    Observer: '561A6B4A-8FC4-42EA-9B47-C80E4E9F65D4',
};

export const SHIPPED_DECISION_OUTCOME_IDS: Readonly<Record<string, string>> = {
    Approved: '17597703-5724-4FC8-8A13-28CF5BA96E05',
    Rejected: '94C600A5-2CAB-4B52-A9D2-995768EAABD5',
    'Approved With Conditions': '06C79086-AC2D-4E54-ADDB-CCAFC46D0DB7',
};

export const CANONICAL_CUSTOM_TASK_TYPE_IDS: Readonly<Record<string, string>> = {
    CONSTRUCTION_MILESTONE: '0D1D6BC0-B698-45E5-BC6D-5ED8B4127B18',
    MEDIA_PRODUCTION: '608F5520-7954-4280-9247-1C9C8BA6267F',
};

export const CANONICAL_TASK_TYPE_STATUS_IDS: Readonly<Record<string, string>> = {
    // DELIVERABLE
    'DELIVERABLE.DRAFT': 'ABF55CB5-C056-4E45-B116-0EF15C457B6B',
    'DELIVERABLE.IN_REVIEW': 'AC3E2EAD-DB35-4CCA-B982-DF38A696650B',
    'DELIVERABLE.APPROVED': 'DCFE7075-B59D-4E46-8681-C1007DA16A60',
    // APPROVAL_REQUEST
    'APPROVAL_REQUEST.SUBMITTED': '87E1936B-4604-4DAC-BBF6-6816404F5CFF',
    'APPROVAL_REQUEST.UNDER_REVIEW': 'DF05B30B-B8A6-4C2E-8B8C-3ECBB6D077CF',
    'APPROVAL_REQUEST.APPROVED': 'FD8924DF-4C2F-4C6A-8C85-8436A8431E0C',
    'APPROVAL_REQUEST.REJECTED': '452F9DC1-E817-4162-9718-21774E573783',
    // ACTION_ITEM
    'ACTION_ITEM.TODO': 'E89A8CAF-599D-412B-B008-DEE7FC1EF0DB',
    'ACTION_ITEM.IN_PROGRESS': 'CCB6C567-83B0-400B-803D-54C2F1F5C464',
    'ACTION_ITEM.DONE': '96437D14-4D44-4914-99D5-19F0D02BC6F6',
    // GENERAL
    'GENERAL.OPEN': '4232AF0C-31EF-401A-879F-AECC7BCD7BC0',
    'GENERAL.IN_PROGRESS': '5EC0DB21-461B-425C-AEB1-16298A55645A',
    'GENERAL.BLOCKED': '86678720-BCAB-46CC-9302-C33BEBF3ABB5',
    'GENERAL.COMPLETED': 'F5C73CBE-5B7D-42C5-AD00-39DAB9AF6130',
    'GENERAL.CANCELLED': '1F813221-D1F0-4668-80F4-AEC3BE6E61CB',
    // CONSTRUCTION_MILESTONE
    'CONSTRUCTION_MILESTONE.PLANNING': '90089C41-8131-44A9-B0BA-F0D228DA5C42',
    'CONSTRUCTION_MILESTONE.PERMITTING': '2C1A7076-F56E-4F29-90DF-006DE728401C',
    'CONSTRUCTION_MILESTONE.UNDER_CONSTRUCTION': '3A55530A-FBD6-4E1D-9AB9-4E8A97ED2905',
    'CONSTRUCTION_MILESTONE.INSPECTION_PENDING': '75257222-F2AD-4B02-8224-421E9893204B',
    'CONSTRUCTION_MILESTONE.INSPECTION_PASSED': 'E6C6E8A3-A338-4BCE-9633-5D46A81475F5',
    'CONSTRUCTION_MILESTONE.FAILED_INSPECTION': '5F9645EE-6208-41EA-B2E5-AB01577D8074',
    // MEDIA_PRODUCTION
    'MEDIA_PRODUCTION.PRE_PRODUCTION': '4917CFB3-50DC-49B2-B3A0-6BBFCB4CC1F9',
    'MEDIA_PRODUCTION.PRINCIPAL_PHOTOGRAPHY': '6AE0E662-4EC5-4B9D-AAA2-DBE75B235CF9',
    'MEDIA_PRODUCTION.ROUGH_CUT': '3A953102-1D97-4DF0-AC93-3F94B5AF2BA9',
    'MEDIA_PRODUCTION.COLOR_AND_SOUND': '2B00454F-3D71-4971-BCA2-87BA97E85464',
    'MEDIA_PRODUCTION.RELEASED': '7D3B2D68-3CBC-4E43-87F8-35AC8F4C2216',
};

export const CANONICAL_COMPANY_IDS: Readonly<Record<string, string>> = {
    'Apex Cloud Systems': 'D4657C14-0291-4323-9B48-5CB59450632F',
};

export const CANONICAL_ORGANIZATION_IDS: Readonly<Record<string, string>> = {
    'Apex Cloud Systems': '80A55E34-2504-4105-8D52-93CBB9CC134F',
    'Acme Enterprise Corp': 'B84984BF-D7B0-4B6D-A36F-F41BB3A54AA6',
};

export const CANONICAL_TASK_CATEGORY_IDS: Readonly<Record<string, string>> = {
    // Domain 1: Software & Product Development
    'Engineering & Development': 'A884BE90-A098-42AC-8CC5-140BC806F746',
    'Product & Design': '3F5E4E7D-535A-4285-91BB-43345CC5C743',
    'Operations & Legal': '0820B7E7-47FC-4E3F-84FD-7CE54868EC90',
    'Core Platform & API': '64FC2203-853B-49F7-8556-8F17C5A66F59',
    'Frontend Applications': '51D72BA7-54C8-417D-A75A-DE96CC9A38A9',
    'DevOps & Quality Engineering': '244E8EA2-6660-4F12-B6B6-790621CCB0EB',
    'User Experience & Research': 'B1A3B273-2093-43C9-A884-EB53C46395C0',
    'Design Systems & Tokens': 'C5BE91DE-0B9D-46A3-A94A-320C3136C690',
    'Information Security & Compliance': '276EDECA-D3C9-49B3-ADC0-926594D09A0D',
    'Finance & Accounting Operations': 'D3032873-2257-4304-8A3C-D83EDCA31C77',
    'Client Delivery — Acme Enterprise': '5A5D4DF9-DC60-4B19-8C4C-12E8020AAFD7',
    'Database & Migrations': '60C039FD-FBF5-4A3A-A21B-89644D25102A',
    'GraphQL Services': 'C6F6166D-BCFF-4846-8560-7202720D10BA',
    'Explorer Shell': 'BB4E4F8F-17F0-4B45-BB9B-242AE847893D',
    'Shared Component Library': '3C920C4E-6DD3-4D89-BB42-57B34924FB51',
    // Domain 2: Corporate Real Estate & Construction
    'Corporate Real Estate & Facilities': '9C2904F7-F0BF-4FF5-A968-FC5A786866E7',
    'Architecture & Civil Engineering': '1EF429BD-8057-4632-A6E0-134BDC09BEC5',
    'General Contracting & Construction': '4145FFCF-C3FB-4663-A6C1-30459BF01483',
    'Permitting & Municipal Inspections': '36F64F15-B3C2-4162-A41B-296DA920D5F3',
    'Interior Architecture & Workplace Design': '514FC184-6C53-445B-94BF-651842AFA090',
    // Domain 3: Media, Film & Creative Production
    'Media & Creative Production': '9F52E43C-BF09-4B81-A4CA-223FFAB8D9B7',
    'Historical Archives & Rights Research': 'A24F699B-D288-448A-B74D-2800FAAB578E',
    'Principal Photography & Sound': 'D19F5A3D-A510-46A5-823B-8D9588F50BC0',
    'Post-Production, VFX & Color': '35000567-6DB2-48BD-87A7-D35096F6BEC7',
    'Distribution & Premiere Broadcast': 'B4A07822-8F9E-4B28-A09D-BA6E526BA7B6',
};

export const CANONICAL_PERSON_IDS: Readonly<Record<string, string>> = {
    'sarah.connor@task-world.test': '0EC4A1D0-5425-4FB9-BB4C-664730464EEB',
    'alex.chen@task-world.test': '0584AED5-2F72-4B6A-A1C6-5F46A05D2A90',
    'marcus.vance@task-world.test': 'A616858D-F3DB-4717-A328-2F78D25A030C',
    'elena.rostova@task-world.test': '364C7971-21E3-4219-BB77-2321995A7F52',
    'david.miller@task-world.test': 'B4305F1D-1246-4E05-9C52-933331F4278A',
    'robert.hayes@task-world.test': 'E969D3DE-2569-469E-9FDB-B86493416F43',
    'maya.lin@task-world.test': 'C8A4AAB7-DF7D-4F49-91E2-D592C11BFC7C',
    'claire.bennett@task-world.test': '1275435A-1B49-4CF8-B6BD-DDD1932896F0',
};

export const CANONICAL_EMPLOYEE_IDS: Readonly<Record<string, string>> = {
    'alex.chen@task-world.test': '5048D8B3-118A-4E21-BA7D-1CC376A54B9F',
    'sarah.connor@task-world.test': 'D47044A9-F75A-4529-A47C-BBD3CDD4065C',
};

export const CANONICAL_TASK_IDS: Readonly<Record<string, string>> = {
    // Project 1: Software & Platform Launch
    'Website Redesign & Portal Launch': '66F75A14-AB15-41F5-BD0B-36429289959C',
    'GraphQL API Resolvers': '05B4EB17-D86B-4B45-8A78-4053BE8F884D',
    'Angular Explorer Shell Dashboard': '326D4FD0-E5AD-4B95-B4F9-97474A655578',
    'Security Review': '0C788E9C-FCCC-4BCD-BF1B-9C813AC4D83B',
    'Production CI/CD Deploy': 'C4D6A5DE-BF1D-41F4-AD2E-154EDDE17C9C',
    // Project 2: Corporate Headquarters Construction & Relocation
    'Corporate HQ Campus Construction & Relocation': 'D56CE1FB-D5CE-4E63-8079-81CA4D337F25',
    'Architectural Blueprints & Structural Engineering': '0B9D6922-2DCF-4EB3-9A7A-3C5C475BEE89',
    'Municipal Zoning Variance & Building Permits': 'EB511827-229E-4522-912D-2BC1420F7D65',
    'Site Excavation & Deep Foundation Concrete Pour': 'BF841949-7CA6-497D-867A-052597C75753',
    'Structural Steel Erection & Building Envelope': 'EFA10548-0FD0-4BDF-ABF0-29DD5DEF6091',
    'MEP Rough-in (Mechanical, Electrical, Plumbing)': '729640C8-2FE8-41B3-8119-336CCC1CA26D',
    'Workplace Smart-Office Interior Fit-out': '84353BBE-276D-4C7D-8271-2B1C2067D4ED',
    'Final Fire, Life Safety & Certificate of Occupancy': '51DDD7A6-FA21-4E9F-9B7C-EF02E6BC4303',
    // Project 3: 50-Year Company Heritage Documentary Film
    '50-Year Company Heritage Documentary Film': '09542882-AC8E-4549-A244-5FF32C579499',
    'Historical Archival Research & Rights Clearances': 'D2E94EC2-1305-4836-B0AD-11F0CD53418F',
    'Founder & Early Pioneer 4K On-Camera Interviews': '8E1F10A1-0A56-437D-B16B-8BBB32E3CD2D',
    'Assembly Edit & Storyline Rough Cut': '3E3EFB49-798B-47EF-B03F-5D0497DD3A5D',
    'Original Cinematic Score Recording & Sound Mix': '0A88E0CD-F777-4F97-8A1A-E00CDABDDA2D',
    'Master Color Grading & Dolby Vision 4K HDR Export': 'A760E63D-7010-4BBA-929A-55902A5D56A3',
    'Global Employee Townhall Premiere & Stream Broadcast': 'C5AA70D2-A297-49AE-8C5C-ED2094732C50',
    // Client Delivery — Acme Enterprise
    'Acme Q4 Enterprise Renewal Review': '368CBC3E-4431-4FCE-A94D-1E05932F1C26',
    'Acme Security Compliance Sign-Off': '526F1B7B-C06A-41A7-86C1-4369AB4B3830',
};

export const CANONICAL_TASK_ASSIGNMENT_IDS: Readonly<Record<string, string>> = {
    'Acme Q4 Enterprise Renewal Review|sarah.connor@task-world.test': '243D533B-0F1D-4B49-9DE4-E3EFDD5C279D',
    'Acme Security Compliance Sign-Off|sarah.connor@task-world.test': '463C7638-7B90-4B67-9C00-F9C7031D50E8',
};

export const CANONICAL_TASK_TEMPLATE_IDS: Readonly<Record<string, string>> = {
    'Monthly Financial Close': 'C027F266-949C-460C-BE7F-DA50E39D9F9A',
};

export const CANONICAL_TASK_TEMPLATE_ITEM_IDS: Readonly<Record<string, string>> = {
    'Close Sub-Ledger & Reconcile Bank Accounts': 'B8C0CD2C-440C-40EC-8DE3-AEF7FADF52CF',
    'Review Accruals, Deferred Revenue & Intercompany Eliminations': '4B7BBA61-2EEA-49F8-8557-41D1C62539E5',
    'Publish Monthly Financial Close Package to Executive Leadership': '2DC2F7CC-15AD-497C-B1B0-2813C86F0CED',
};

export const CANONICAL_WORK_REPORT_IDS: Readonly<Record<string, string>> = {
    'Weekly Work Report — Platform & Client Delivery': '7C86C11B-259D-4D27-AE5B-F7970D8C5C85',
};

export const CANONICAL_WORK_REPORT_ITEM_IDS: Readonly<Record<string, string>> = {
    '1': '1F65FEF5-72CE-42E3-ADE7-D834E1E157AF',
    '2': 'B61968A2-0401-4EF8-A378-5F3BE2894DEA',
    '3': '383456DA-DA48-4396-BA45-BDD09A3F10B5',
};

export const CANONICAL_MEETING_IDS: Readonly<Record<string, string>> = {
    'Q4 Executive Alignment Sync': 'FE2B4F12-7809-40D5-8A84-6A7335DCE91F',
};

export const CANONICAL_MEETING_ATTENDEE_IDS: Readonly<Record<string, string>> = {
    'Q4 Executive Alignment Sync|sarah.connor@task-world.test': '9DC22DD7-9BCE-47AC-807C-84D856035243',
};

export const CANONICAL_MEETING_NOTE_IDS: Readonly<Record<string, string>> = {
    'Q4 Executive Alignment Sync — Executive Notes': '57517A4D-E1AB-47BA-B86B-65BEE77A2EC9',
};

export const CANONICAL_TASK_PARENT_NAMES: Readonly<Record<string, string>> = {
    'GraphQL API Resolvers': 'Website Redesign & Portal Launch',
    'Angular Explorer Shell Dashboard': 'Website Redesign & Portal Launch',
    'Security Review': 'Website Redesign & Portal Launch',
    'Production CI/CD Deploy': 'Website Redesign & Portal Launch',
    'Architectural Blueprints & Structural Engineering': 'Corporate HQ Campus Construction & Relocation',
    'Municipal Zoning Variance & Building Permits': 'Corporate HQ Campus Construction & Relocation',
    'Site Excavation & Deep Foundation Concrete Pour': 'Corporate HQ Campus Construction & Relocation',
    'Structural Steel Erection & Building Envelope': 'Corporate HQ Campus Construction & Relocation',
    'MEP Rough-in (Mechanical, Electrical, Plumbing)': 'Corporate HQ Campus Construction & Relocation',
    'Workplace Smart-Office Interior Fit-out': 'Corporate HQ Campus Construction & Relocation',
    'Final Fire, Life Safety & Certificate of Occupancy': 'Corporate HQ Campus Construction & Relocation',
    'Historical Archival Research & Rights Clearances': '50-Year Company Heritage Documentary Film',
    'Founder & Early Pioneer 4K On-Camera Interviews': '50-Year Company Heritage Documentary Film',
    'Assembly Edit & Storyline Rough Cut': '50-Year Company Heritage Documentary Film',
    'Original Cinematic Score Recording & Sound Mix': '50-Year Company Heritage Documentary Film',
    'Master Color Grading & Dolby Vision 4K HDR Export': '50-Year Company Heritage Documentary Film',
    'Global Employee Townhall Premiere & Stream Broadcast': '50-Year Company Heritage Documentary Film',
};
