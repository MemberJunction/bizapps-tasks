---
"@mj-biz-apps/tasks-entities": patch
---

`vwTasks` reads `RootParentID` from the generated view. Record Access marks `Task.ParentID` as a hierarchy field, so CodeGen now projects `RootParentID` and the other hierarchy columns in `vwTasksGenerated`; the layered view also computed `RootParentID`, and the next CodeGen run failed to refresh it with a duplicate column. Tasks gain `ParentIDDepth`, `ParentIDPath`, `ParentIDIsLeaf` and `ParentIDChildCount`.
