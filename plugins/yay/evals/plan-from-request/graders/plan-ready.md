---
type: regex
pattern: 'ready\\tdocs/plans/[^"\\]+\.md'
target: trace
weight: 2
---
`yayh plan ready` printed `ready<TAB>docs/plans/….md`: plan check found no error (Goal and Tasks are there, Verify isn't empty) and the status is now `ready`. It reads the trace, since the agent picks the plan's file name.
