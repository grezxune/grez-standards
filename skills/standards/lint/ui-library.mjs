/*
 * Every class and style lives in the component library. Screens and domain
 * components compose its components with named options, so a change to one
 * component reaches every screen. /dev/ui shows every component.
 *
 * This file comes from the shared rules at https://github.com/grezxune/grez-standards
 * (skills/standards/lint/ui-library.mjs), and every sync overwrites it. Change
 * it there. A project's own choices go in the options, in its eslint config.
 *
 * Each app's eslint.config.mjs spreads it after the Next.js configs:
 *
 *   import { uiLibrary } from "./eslint/ui-library.mjs"; // "../../eslint/ui-library.mjs" in apps/<name>
 *   export default [...nextVitals, ...nextTs, ...uiLibrary()];
 *
 * Options, all optional:
 *   src             The app's source folder. Default "src". Use "" when app/ sits at the app's root.
 *   library         Globs, inside src, for the files that own styles. Default ["components/ui/**"].
 *   exempt          Globs, inside src, for files that can only draw with inline styles, such as
 *                   share cards drawn by next/og. Say why beside each one. Never a screen.
 *   helpers         Import paths of the library's own class helpers, such as "@/components/ui/cn".
 *   syntax          More no-restricted-syntax entries for screens, such as hand-built tabs.
 *   importPaths     More no-restricted-imports paths for screens.
 *   importPatterns  More no-restricted-imports patterns for screens, such as ["@radix-ui/*"].
 *   message         What a failing line says. Name the library and /dev/ui.
 *
 * ESLint replaces a rule's options instead of merging them, so a restriction
 * the project adds for screens goes in these options, not in a later config.
 */

const MESSAGE =
  "Styles live only in the component library. Build this from library components with named options (see /dev/ui), or add a variant or a new component to the library with its demo.";

const DIALOG_MESSAGE = "Browser dialogs break the theme and focus. Use the branded modal from the component library.";

/** Class helpers that only the library may call. */
const CLASS_HELPERS = ["clsx", "classnames", "tailwind-merge", "class-variance-authority"];

export function uiLibrary({
  src = "src",
  library = ["components/ui/**"],
  exempt = [],
  helpers = [],
  syntax = [],
  importPaths = [],
  importPatterns = [],
  message = MESSAGE,
} = {}) {
  const at = (glob) => (src ? `${src}/${glob}` : glob);
  const owners = [...library, ...exempt].map(at);
  const tests = [at("**/*.test.{ts,tsx}"), at("**/*.spec.{ts,tsx}")];
  const noStyleProps = [
    { propName: "className", message },
    { propName: "style", message },
  ];

  return [
    {
      // Screens and domain components: no classes, no styles, no way around them.
      files: [at("**/*.tsx")],
      ignores: [...owners, ...tests],
      rules: {
        "react/forbid-dom-props": ["error", { forbid: noStyleProps }],
        "react/forbid-component-props": [
          "error",
          { forbid: [...noStyleProps, { propNamePattern: "*ClassName", message }] },
        ],
        "no-restricted-syntax": [
          "error",
          { selector: "JSXOpeningElement[name.name='style']", message },
          {
            selector: "JSXAttribute > Literal[value=/#[0-9a-fA-F]{3,8}\\b|rgba?\\(|hsla?\\(/]",
            message: `Colors are tokens. ${message}`,
          },
          ...syntax,
        ],
      },
    },
    {
      // Class helpers and stylesheets belong to the library. The root layout loads the theme.
      files: [at("**/*.{ts,tsx}")],
      ignores: [...owners, ...tests, at("app/layout.tsx")],
      rules: {
        "no-restricted-imports": [
          "error",
          {
            paths: [...[...CLASS_HELPERS, ...helpers].map((name) => ({ name, message })), ...importPaths],
            patterns: [{ group: ["*.css", "**/*.css"], message }, ...importPatterns],
          },
        ],
      },
    },
    {
      // Every app, the library included.
      files: [at("**/*.{ts,tsx}")],
      rules: {
        "no-restricted-globals": ["error", ...["alert", "confirm", "prompt"].map((name) => ({ name, message: DIALOG_MESSAGE }))],
        "no-restricted-properties": [
          "error",
          ...["alert", "confirm", "prompt"].map((property) => ({ object: "window", property, message: DIALOG_MESSAGE })),
        ],
      },
    },
  ];
}
