# Correct Admin Control Panel navigation

## Finding
The screenshot shows both **Admin Control Panel** and **Licensing & Registration** highlighted. In `Sidebar.tsx`, the active-link check treats any child of `/admin` as active for the `/admin` link. The same active flag cancels clicks, so clicking Admin Control Panel from an administrative subpage does not return to the panel.

This confirms the persistent highlight and blocked return to the panel. It does **not** yet explain every reported instance of unrelated links refusing to open; that needs browser reproduction.

## Proposed changes
1. Make Admin Control Panel active only on `/admin`. Keep appropriate detail-page highlighting for individual operational links and ancestor hints for expanded groups.
2. Separate active styling from repeat-click prevention: only suppress an ordinary click when its destination is the current location, never because a parent link is highlighted. Preserve modified clicks and navigation to a different query or fragment.
3. Reproduce navigation in an existing authorised synthetic QA session: Admin Control Panel → Licensing & Registration → Form Management → Admin Control Panel → another permitted section. If unrelated links still fail, identify their actual blocker before changing anything else.

## Verification
- Add regression tests for the `/admin` index, administrative children, genuine detail routes, same-destination clicks and parent-return clicks.
- Run the relevant sidebar and navigation tests without removing or weakening existing checks.
- Check desktop and mobile menu navigation, collapse/reopen behaviour, page URL and active selection; inspect runtime errors.
- If an authorised QA session is unavailable, report browser verification as blocked rather than claiming success.

## Scope and safeguards
Frontend navigation only. Preserve database-driven menus, permissions, regulator scope, subscription gates, existing records and all certification holds. No new accounts, genuine-account use, outbound emails, payments, publishing or backend changes.

## Technical approach
Use a small shared route-matching helper for sidebar selection and an independent exact-destination check for click suppression. Reuse existing sidebar test patterns; retain group expansion and scroll behaviour.
