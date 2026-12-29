## UI

Every screen is built from the component library, so a change to one component reaches every screen that draws it.

- The component library owns every class and token: layout (stack, row, grid, split), text and headings, controls, feedback, tables, and the app shell. In a single app it is `src/components/ui/`. In a monorepo, a component two apps draw lives in `packages/ui`, and a component only one app draws stays in that app's `src/components/ui/`.
- Screens and domain components compose library components. Lint enforces it with `eslint/ui-library.mjs`, a shared file that every sync of these rules overwrites. Outside the library it fails `className`, `style`, and `*ClassName` props, `<style>` tags, color values, class helpers, CSS imports, and browser dialogs.
- Every app's `eslint.config.mjs` spreads `uiLibrary()` from that file. The app's own exemptions and extra restrictions go in its options. Never copy its rules into the config or loosen them there.
- Component props take named options such as `tone="muted"`, `columns="fields"`, or `gap={4}`, never raw classes or values.
- A missing piece becomes a new component or a new variant of one. A pattern that shows up twice becomes a component, and both uses move onto it.
- `/dev/ui` is each component's spec. It demos every shared component in each of its states, the way screens use it, and its labels say what each state does. It is a 404 outside development, and a test fails when a component has no demo. A change to a component updates its demo in the same commit.
- Words stay whole. Every heading and every other line of display type goes through one library component, which sizes the type to its own column so the longest word fits on one line. Only reading text may break a word, for a long link or email address. After a change to type or layout, open every page from 320 to 1920 pixels wide and find no split word. The reference build is `skills/standards/headings/` in https://github.com/grezxune/grez-standards.
- Placeholder text is real text. The library sets its color once, on the shared field class, to the theme's muted text token at full strength. It holds 4.5:1 on the field's own background in both themes, and it stays lighter than typed text. Never fade it with an opacity such as `/70`, and never leave it to the browser's default. An editor or a picker that draws its own empty text follows the same rule.
- Tokens for color, type, spacing, radius, shadow, and motion live in the library's theme CSS, `globals.css` in a single app. `DESIGN.md`, or `UxStyle.md` in an older repo, sets the direction, names the tokens and each component, and leaves how a component behaves to its demo. Read it before changing UI.
- Every other rule in the theme CSS sits in a Tailwind layer: `@layer base` for element selectors such as `body > *`, `@layer components` for helper classes. A component's utility classes then always win. Unlayered CSS beats every layer, whatever its specificity.
- Ship a light and a dark theme with next-themes: `defaultTheme="system"` and `enableSystem`, plus a control that offers System, Light, and Dark.
- Never use a scroll indicator, animated dots, or "scroll" hint text.
- Never use Tailwind's `!` important modifier. Fix the layout or hierarchy instead.
- Use the project's branded modal for every alert, confirmation, and prompt. Never call `alert()`, `confirm()`, or `prompt()`.

### Shell and scrolling

- The window scrolls the page, so `sticky` elements stick to the window.
- A sidebar is `sticky top-0 h-dvh` beside the main column. It fills the window's height and stays in place as the page scrolls. Its nav scrolls inside it when it runs long, and its footer stays pinned to the bottom.
- A header is `sticky top-0`. A sidebar under a header sticks just below it and fills the rest of the window's height.
- The page stays inside the window's width: layouts constrain themselves, and a wide table scrolls inside its own frame. Set `overflow-x: hidden` on `html` and `overflow-x: clip` on `body`. `hidden` on `body` makes the body its own scroll container, and every sticky element scrolls away with the page.
- `/dev/ui` draws inside the app shell, so the gallery is itself a page taller than the window. After changing the shell or the theme CSS, scroll it and check that the sidebar and header stay in place.
