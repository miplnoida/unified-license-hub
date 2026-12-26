# Staff with several sectors, sectors with several officers

## Goal

One officer can manage several sectors, and several officers can manage the same sector. Changing one responsibility never changes another, or any form, fee, workflow or ownership. Everything stays in this draft.

## What exists today

The app can already store several sectors per officer. These faults are in how changes are saved and applied. I found them in the code and will reproduce each on screen before fixing it.

| Action | What goes wrong |
|---|---|
| Add a second sector for the same area of work | The first is removed, and shared dates are overwritten |
| Remove an officer from one sector | The whole responsibility ends, including other sectors |
| Remove the last sector | The officer then covers every sector |
| Untick an area of work for a sector | Nothing is removed |
| Edit a mix of sectors, sub-sectors and institutions | Only one type is kept |
| Use a sub-sector or future responsibility | Work allocation counts the whole sector, or counts it early |
| Two administrators save together | One can overwrite the other |
| Add or remove a single sector | The "not your own, not another regulator's" check is skipped |
| Assign an application | The server accepts any account |

## Your access decisions

- **Applications:** an officer whose licensing responsibility names specific sectors gets no access at all to other sectors' applications. Today any officer allowed to view applications sees every sector's.
- **Ended responsibilities:** when all of an officer's responsibilities for one area of work have expired or ended, that area is refused until a valid one is assigned. Other areas of work are unaffected.
- **Never had a responsibility:** access stays as it is today.

## Existing staff

Both access rules apply to everyone **from the moment you accept**. I left out a switch or waiting period, because it could leave expired responsibilities open indefinitely. Your review before acceptance is the safeguard:

1. I prepare a read-only impact check, with exact steps for you to run in the main project's chat. It changes nothing there, and I do not run it myself.
2. For each affected person it shows the area of work, current responsibility, access after the change, applications, records and pending tasks affected, the reason, and the recommended correction.
3. You correct what needs correcting, such as extending a date, then run it again just before accepting.
4. I recommend HOLD until you have reviewed the real results.

## Your six approved points

1. AML/CFT is left out of both rules and stays completely unchanged.
2. Roles that can view all institutions are included if the person's own responsibility is sector-limited or ended. Super Administrators are exempt, and unrelated administrative permissions stay.
3. A first responsibility that starts later leaves today's access unchanged until that date.
4. A person named in a workflow step cannot act outside their sectors. A supervisor must change the approver or widen the responsibility.
5. An application with no recorded sector is hidden from sector-limited officers. Other authorised staff still see it.
6. Only applications and their own records are hidden by sector. Institutions and issued licences keep their existing access rules.
