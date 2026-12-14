# Entity 360: left navigation scrolling and Web Users

## What you reported
1. On the Entity 360 page the left section list does not scroll properly and gets stuck on screen in some sections.
2. There is no Web Users entry in that list, so the institution's Primary User and Secondary Users cannot be seen there.

## What I found
- The left list is pinned to the top of the screen on wide screens, but it has no height limit and no scrolling of its own. It holds 5 fixed entries plus up to 22 grouped sections and the "View as at a date" button, so it is taller than most screens. On a short section it stays pinned and its lower entries can never be reached; on a long section it only moves once the whole page has been scrolled to the end.
- The Web Users panel (Primary User card, list of Secondary Users, create / edit / activate / reset actions) already exists, but only on the older institution detail page. The institutions list now opens Entity 360 instead, and nothing links to the older page any more, so the panel is unreachable from the menu.
- Entity 360 and the Web Users panel identify the institution the same way, so the existing panel can be shown in Entity 360 as it is.

## What will change
### 1. Left navigation scrolling
- On wide screens the list stays beside the content but gets its own scroll area limited to the visible screen height, so every entry is reachable whatever the length of the open section.
- The selected entry is brought into view when the page opens on a section through a link.
- "View as at a date" stays at the bottom of the list, always visible, outside the scrolling part.
- On narrow screens the list keeps flowing above the content as it does today.

### 2. Web Users in Entity 360
- Add a **Web Users** entry under **Identity & authorisation** in the left list.
- Opening it shows the existing Web Users panel for that institution: the Primary User, the Secondary Users, their status, and the existing actions.
- It can be opened directly by link (`?section=web_users`).
- The entry is shown only to staff who hold the user-management view permission. The server still decides who may read the list and who may create, change or remove users; a refused read shows the existing "may not have permission" notice, never an empty list.

## What stays the same
- No change to who can see or manage web users, the single Primary User rule, Primary User replacement, or the access-request process.
- No database or server change, no data change.
- The older institution detail page is left as it is.
- Other Entity 360 sections and their content are untouched.

## Checks
- Automated tests: Web Users entry appears with the permission and is hidden without it; selecting it shows the panel for the right institution; the link opens it directly.
- Browser check of the left list at a short window height (about 626 px, as on your screen) and a tall one: last entry and "View as at a date" reachable on Overview and on a long section.
- A signed-in check with real institution users needs an approved test session; if none is available I will say so rather than mark it verified.

## Technical details
- `src/pages/entities/Entity360Detail.tsx`: make the `nav` card a flex column with `lg:max-h-[calc(100vh-<header offset>)]`, inner `overflow-y-auto overscroll-contain` list, footer with the as-at popover; `scrollIntoView({ block: 'nearest' })` on the active `NavButton`. The page scrolls inside `main.overflow-y-auto` (AppShell), so `sticky` is relative to that container and the offset must account for the app header.
- Add `'web_users'` to `ViewKey`; lazy-load `@/components/entity-detail/WebUsersTab` inside `Entity360TabBoundary` with `entityId={entity.id}` and `entityName={entity.name}`.
- Gate the nav entry with `useUserDynamicPermissions().hasPermission('user_management', 'view')` (same source as `PermissionGate`); `list-web-users` remains the boundary.
- New test beside `src/test/entity360TabBoundary.test.tsx`.
