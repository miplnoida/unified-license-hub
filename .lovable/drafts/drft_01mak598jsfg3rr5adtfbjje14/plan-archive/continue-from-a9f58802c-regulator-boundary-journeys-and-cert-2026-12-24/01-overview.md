# Continue from `a9f58802c`: regulator boundary, journeys and certification

You have already approved this scope in chat, and your later safeguards are included. The card's Approve button only lifts the edit lock. Execution then runs without another planning cycle.

## Result of action 1: existing defect, not a new regression

- Before this draft, the application list rule opened every application to any internal staff member holding the application view permission. It never looked at the regulator. The saved earlier version of the rule shows this.
- This draft added sector limits for staff who have responsibilities. It deliberately left staff with none on their old access, so the gap stayed open.
- The workflow approval check has the same gap: it tests the approver role and this draft's sector limit, not the regulator.
- Officer 107 belongs to a different regulator and still passes today's check on APP-2026-000002.

## The access rule to build

| Staff member | Applications they can reach |
|---|---|
| No recorded responsibility | Their own regulator's, as far as their role already allows |
| Active responsibilities | Only the sectors and regulators in those responsibilities |
| Ended or expired responsibilities | None for licensing, as you decided earlier |
| Explicit multi-regulator authority | Each regulator actually named for them |
| No regulator recorded for the staff member | None, matching your 2 December decision |
| Super Administrator | Unchanged |

- "Explicit" means an active responsibility under that regulator, or a role limited to named regulators.
- The general "all" setting carried by ordinary officer roles does not count. Counting it would keep the gap open. The broad "view all institutions" right does not cross regulators either.
- A sector responsibility never opens an application unless the regulator also matches.
- **The earlier exception is removed.** It let a sector responsibility alone open an application with no regulator. The regulator will now be read from the application's own records, such as its form. If none can be established, only a Super Administrator can open it, and it is listed for resolution. No regulator is assigned automatically.
- Multi-regulator authority only widens which regulators are reachable. It never adds a permission the role does not hold.
- Applicants, authorised Finance staff, independent approvers and legitimate background work keep their access.
- No role permission changes and nobody is given a responsibility automatically.
- Any real staff member who would lose access appears by name in the impact assessment before you accept.
