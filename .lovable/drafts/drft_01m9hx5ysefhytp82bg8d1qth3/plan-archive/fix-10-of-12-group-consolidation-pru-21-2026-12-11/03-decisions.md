# Decisions

## Elimination matching (answered: chosen per amount)

- Each methodology rule that marks an amount "eliminate" lists its own exposure types (`exposure_types` on the rule, e.g. Gross loans: loan; Customer deposits: deposit). The exposures of those types between consolidated members, for the period, are taken off that amount.
- No type listed on a marked amount: nothing is taken off, and the run carries a warning naming the amount.
- Stored methodologies are not rewritten. Their marked amounts have no types yet, so they eliminate nothing until an officer saves a new methodology version with types chosen; Section 0 lists them.
- The group-wide "Exposure types eliminated on consolidation" list stays stored and shown but no longer drives the amounts; the editor offers per-amount type tick boxes, limited to the five existing exposure types. `tg_gcm_validate` is extended to check the per-rule types (existing rows still pass).
- An exposure counts only when both parties are consolidated (full or proportional) members; an exposure with a proportional member is taken at that member's ownership share.

## Equity-method members (answered: not summed)

- Only full and proportional members are summed. Equity-method members are not added into any amount and their exposures are not eliminated.
- They are recorded on the run and shown on the Consolidated tab as "Equity method — not consolidated line by line"; they do not count as missing data for the period's data state.
- This differs from today, where equity-method members count in full; Section 0 lists the groups that have such members.

## Uneven ratio inputs (answered: withhold the ratio)

- A ratio is published only when every input amount was reported by the same set of summed members. Otherwise the ratio is stored and shown as "Not available", with the members missing each input; no figure is published.
- The input amounts themselves are still shown, each with the members counted.
- Covered by a rolled-back server check (capital from three members, risk-weighted assets from two: ratio withheld, members named).
