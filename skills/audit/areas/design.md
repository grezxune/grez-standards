# Design

Every screen comes from the component library, works for every user, and fits every screen size and theme.

- **Screens use the library.** Every app's lint spreads `uiLibrary()` and passes. Verify: `lint.txt` and `sync-check.txt`. Miss: medium for each app with the rule off, with the count of files that style themselves.
- **Every component has its spec.** `/dev/ui` demos every component in every state, and its coverage test passes. Verify: the coverage test and the gallery. Miss: medium.
- **The design doc is true.** `DESIGN.md`, or `UxStyle.md` in an older repo, names the tokens and components, and the theme CSS matches it. Verify: compare the two. Miss: low.
- **Everyone can use it.** Main routes have no serious or critical accessibility violations. Text meets WCAG AA contrast (4.5:1, or 3:1 for large text and control edges). Every action works by keyboard with a visible focus ring. Verify: Lighthouse accessibility audits in `lighthouse-*.json`, then tab through each main route. Miss: high for a serious or critical violation or an action the keyboard can't reach, medium otherwise.
- **It fits every screen.** No page scrolls sideways at 320, 768, or 1440 pixels wide, and touch targets are at least 44 pixels tall. Verify: load each main route at each width. Miss: medium.
- **Both themes work.** Light and dark themes both pass contrast, the app follows the device until the user picks one, and the control offers System, Light, and Dark. Verify: load each main route in each theme. Miss: medium.
- **Every state is designed.** Every view that loads data has loading, empty, error, and long-text states. Verify: the gallery and each view's code. Miss: medium.
- **Forms guide the user.** Every field has a label, errors show beside the field that caused them, submit shows progress and blocks double sends, and server errors reach the user in words. Verify: use each main form. Miss: medium.
- **The install offer follows the pattern.** An app with the `install` part offers one banner, captures the install event, and hides the banner once the app is installed. Verify: `conform.txt` (the `install.*` checks). Miss: medium.
- **A rebuild stands on its own.** An app with the `rebuild` part serves every asset itself, builds every absolute URL from the domain that serves it, and fails its build on the old site's hosts. Verify: `conform.txt` (the `rebuild.*` checks), then a share preview of the home page and one inner page. Miss: high when a page loads, links to, or shares a URL on the old site, medium for a missing check.
- **Copy is plain.** UI text follows the writing rules, with no placeholder text left in. Verify: read each main route. Miss: low.
