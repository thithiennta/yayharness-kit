---
type: regex
pattern: 'artifact new plan .{0,300}?roadmap=R-2'
target: trace
---
The plan is created for R-2 with `yayh artifact new plan … roadmap=R-2` (so it gets `id: P-1` and `roadmap: R-2` and the Goal, Tasks, Verify and Risks sections from the template). It reads the trace, since the agent picks the plan's file name.
