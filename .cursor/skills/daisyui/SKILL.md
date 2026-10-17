---
name: daisyui
description: >-
  daisyUI 5 class names for this Rails app (ERB, Tailwind 4, no Node). Use when
  writing or changing views, layouts, buttons, navbar, forms, menus, dropdowns,
  alerts, tables, modals, or other daisyUI UI. Do not use for identity, palette,
  or type — those follow docs/reference/style.md.
metadata:
  version: 5.7.x
  source: https://daisyui.com/SKILL.md
---

# daisyUI 5 (conectar)

Catalog of class names. This app already has daisyUI. Do not install it again.

## This repository

- Standalone files in `app/assets/tailwind/daisyui.js` and `daisyui-theme.js`. Tailwind 4 via `tailwindcss-rails`. **No Node, no `package.json`, no daisyUI CDN, no `npm i daisyui`.**
- Themes `conectar` (light, default) and `conectar-dark` (`prefersdark`) are already in `app/assets/tailwind/application.css`. Do not add `light`/`dark` or invent tokens.
- Paleta, tipo, raio, ícones e chrome: [docs/reference/style.md](../../../docs/reference/style.md). Isso manda sobre o default da biblioteca. Botão padrão: `btn` + `bg-base-content text-base-100`. Secundário: `btn-outline`. **`btn-primary` (cromático) só quando o layout ou o usuário pedir.**
- Views are ERB, not JSX. Phosphor via `<%= icon "name" %>` (`rails_icons`). New icon: download only that SVG into `app/assets/svg/icons/phosphor/regular/`.

## When to use

Read this skill (and [components.md](components.md) for the chosen component) whenever the work is HTML/ERB UI: layout, button, navbar, form, menu, dropdown, alert, table, modal, theme.

Do not use it to change identity, hosts, or stack. Do not follow the public install/CDN sections of the upstream skill.

## Usage rules

1. Style an element with daisyUI class names (component + part + modifier). If that is not enough, add Tailwind utilities (`btn px-10`).
2. If specificity blocks a utility, `btn bg-red-500!` — only as a last resort. Prefer theme tokens (`bg-base-100`, `text-base-content`, `bg-base-content`). Do not reach for `btn-primary` unless the layout asks for the chromatic.
3. If daisyUI has no component, use Tailwind utilities. Do not write a CSS file for a one-off.
4. Layouts that use `flex`/`grid` get responsive prefixes.
5. Only current daisyUI class names or Tailwind utilities. No extra webfont. No placeholder images from picsum; brand lives in `/brand/`.
6. Body already has `bg-base-100 text-base-content`. Do not repeat without a reason.
7. Type scale and weights: [docs/reference/style.md](../../../docs/reference/style.md) (Outfit 16 px / 400 by default).
8. Before writing a component, pick it from the list in [components.md](components.md) by **function**, not by the user's exact word. Then obey that component's syntax and constraints.
9. Extra numa ficha Formable (membros, papéis, grupos): `Formable::RelationList` / `card card-border bg-base-200`. Picker N:N de edição no mesmo card de gestão, não como field solto. `main` com extras: `gap-4` (show do grupo), não o `gap-6` da account.
10. Utilitário Tailwind novo só depois do CSS compilado o incluir — o watcher pode não ver overlay (`left-0 w-full` já na folha vs `inset-x-0` que não saiu).

## Class categories

These names are for reference only. Do not put them in HTML.

`component` · `part` · `style` · `behavior` · `color` · `size` · `placement` · `direction` · `modifier` · `variant` (`variant:utility`)

## Semantic color utilities

Use theme tokens with Tailwind color utilities and opacity: `bg-primary`, `border-base-300`, `text-base-content/70`. Radius tokens: `rounded-box`, `rounded-field`, `rounded-selector`.

Do not define a new `@plugin "./daisyui-theme.js"` block unless the task is to change the palette in `application.css` to match docs/reference/style.md. Radius already comes from the theme (`rounded-box` / `rounded-field`).

## Components

Full class lists, syntax, and rules: [components.md](components.md).

Navbar: three-slot flex (`flex-1` | auto | `flex-1`). Center links (How it works, Plans, Documentation, Download disabled) from `md`. Logged-out: Create account from `sm` (`h-8` / `text-sm`); Log in from `sm` but `md:hidden lg:inline-flex` (tablet keeps only Create account beside Download). Logged-in: Dashboard from `sm`. Hamburger is `md:hidden`. Mobile `details` mirrors those CTAs plus the anchors. Lockup stays `h-8 w-[7rem] shrink-0` at every viewport.
