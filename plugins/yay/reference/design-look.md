# yay design look

Every prototype (the picture's mockup in `preview.md`, `/yay:design`'s canvas or HTML file) is drawn in **one look: shadcn/ui, minimal**, on every surface, admin or storefront. It's for review: simple to read, colors that don't get in the way. A look the user names wins.

- **Tokens:** white background; text `#09090b`; muted `#f4f4f5` with muted text `#71717a`; borders `#e4e4e7`; primary `#18181b` with `#fafafa` text; destructive `#dc2626`. Radius 8px. Inter (in an HTML file, `system-ui`), 14px body; headings weight 600.
- **Components** by their shadcn names (Button, Input, Select, Switch, Checkbox, Tabs, Card, Badge, Table, Dialog, Alert, Toast); icons as lucide-style inline stroke SVG, never emoji.
- **Minimal:** one primary button per screen, no color beyond the tokens, no gradients or heavy shadows, labels above fields, real copy and sample data, no lorem ipsum.
- **Canvas:** use this look and don't ask about a design system, unless the user names one.

**What the build follows:** the design's content, not this look. `/yay:implement` builds the screens, flow, states, copy and Acceptance of `UX-<n>` with the plugin's own components and styles. A plugin doesn't take on shadcn to match a prototype.
