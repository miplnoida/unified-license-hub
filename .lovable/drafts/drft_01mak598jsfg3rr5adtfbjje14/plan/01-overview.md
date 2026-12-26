# Real Estate under Apex, then the final acceptance verdict

## What is wrong today
- Real Estate is active but has no regulator, which is intended and stays that way.
- **Anisha:** she already works for International Bank Regulators, so a Real Estate entry under Apex is refused once she works for both.
- **Aarti:** she has no regulator of her own. After her Education & Training entry, the app would place Real Estate under Apex only because of that other sector. You asked for this not to be inferred.
- The rule that opens applications already uses the regulator recorded on each application together with the officer's authorised sector. It does not need changing.
- Your app has one approved Real Estate application and licence under Apex, and one of each under Saint Lucia. Both keep their owners.

## The correction
1. **Explicit choice.** When an administrator edits a person's existing Licensing & Authorisation responsibility under Apex, Real Estate can be ticked and saved there. The regulator is the one named on that responsibility.
2. **No guessing.** The app stops working out Real Estate's regulator from a person's other sectors. It uses only the person's own recorded regulator or an existing Real Estate entry. Otherwise it refuses and explains where to add the sector.
3. **Checked on the server.** The server makes the same checks on every save, so a direct request cannot get around the screen:
   - Only an authorised administrator can save, only for a regulator they manage, and never for themselves unless they are a Super Administrator.
   - A sector with no regulator can be placed under an explicitly chosen regulator only for Licensing & Authorisation. That regulator must be active.
   - A sector owned by one regulator cannot be added under another, unless a recorded regulator duty already covers it.
   - A saved Real Estate entry cannot later be moved to another regulator or area of work to get around these checks.

Nothing else changes: the sector list, applications, licences, workflows, fees, forms, roles and approval rules stay as they are. This change edits no existing records, and no real employee is given anything.

## What I will verify
Example officers matching Anisha's and Aarti's planned responsibilities and roles will be used, with Real Estate set up as it is in your app.

| Check | Expected |
|---|---|
| Aarti's example officer reviews an Apex Real Estate application | Allowed at the officer stage; final approval refused |
| Anisha's example officer decides an Apex Real Estate application | Allowed at final approval only; her own work refused |
| Either opens the Real Estate records owned by Saint Lucia | Refused, even though both also cover Saint Lucia sectors |
| An officer for another Apex sector, or for another regulator | Refused |
| An officer with no responsibility for Real Estate | Refused |
| A Real Estate application with no recorded regulator | Super Administrator only |
| Real Estate access opening other areas, such as complaints, returns or finance | Refused |
| Direct requests: an officer without administrator rights, an administrator of another regulator, or an administrator adding their own entry | Refused; nothing saved |
| Direct requests: Real Estate under Apex for another area of work, under an inactive regulator, or another regulator's sector under Apex | Refused; nothing saved |
| Real Estate's regulator after every step | Still empty |
| Administrator steps for both people, on screen from start to finish | Every entry saves as approved |

Then I run only the tests that touch responsibilities, licensing stages, approval independence and regulator boundaries, plus the build and code checks. All existing release gates stay in force, including the AML/CFT freeze.

## Aarti's Saint Lucia entry
Your answer is recorded: ten active sectors, listed separately. The edit screen lets an administrator tick them together, so I will trial that shorter route and include it in the steps if it works.

## What you get at the end
- The six acceptance answers, updated.
- The corrected administrator steps, taken from the on-screen trial.
- A final **SAFE TO ACCEPT** or **HOLD**. It becomes SAFE TO ACCEPT only if every check above passes and nothing new is found.

Still pending and not acceptance blockers: the AI Investment fee, Fit & Proper for Education & Training and AI Investment, and the Finance check on APP-2026-002033.

Once you approve, I go through to the final verdict without another planning round. I will not accept, merge, publish or deploy anything.
