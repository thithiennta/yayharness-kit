---
type: regex
pattern: '(src|href)\s*=\s*\S?https?://'
match: not_contains
target: { source: file, path: .yay/designs/gift-returns.html }
---
