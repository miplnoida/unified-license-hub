## 1. Functional verification

1. **Scenario 10:** a planned responsibility seen on screen, with no access before its start date.
2. **Scenario 25:** each refusal seen on screen, with nothing saved.
3. **Scenario 26:** run from the start as written, with browser evidence.
4. **Conduct risk digest:** run it for two regulators. Each one's authorised staff get only their own institutions; everyone else gets nothing.
5. **Supervision test:** correct its outdated setup only. Every expected result stays as written.
6. **New automated tests** for the database rules added since the returns fix: licence and assessment responsibility, letters, unknown records, renewals, the document register and the activity log. Each has an allowed and a refused case.
7. **Renewal applications:** a properly approved renewal application completes. These must all be refused, with nothing changed:
   - an application that is not approved
   - another licence's application
   - an application already used
   - a renewal opened by hand
   - a forged approval signal
   - the applicant or filer approving their own application

   This route depends on one of the app's newer changes, so it runs straight after section 2.

Each result and its evidence is saved as it finishes.

## 2. Combine with the app

1. Save, check the app's latest version again, then bring it into this draft. The update runs between two turns, and the conflicts are settled in the next one.
2. Settle the three overlapping licence rules so both sides' behaviour and protections remain. The app's block on skipping licence steps, and on writing licence history directly, stays.
3. Settle the shared screens: application list, licence step panel and application actions.
4. Retest what the combination touches: suspension and reinstatement, renewal, final approval, no-fee requests, reviewing-officer assignment and the application list.

## 3. Release checks, on the combined version

- **Security protections:** every protection added in this draft and in the app's newer changes is checked again on the combined version, including the renewal exception.

These run side by side where possible.

- **Independent review** of the full difference by a separate reviewer. Critical and High findings are fixed and retested.
- **Full test suites**, build and type check. A failure is compared with the app's own version before it is called old.
- **Upgrade and rollback rehearsal** on this draft's filled database, with record counts and content compared before and after. The rehearsal undoes itself: existing records and the change history must be identical afterwards, and that is proven, not assumed.
- **AML/CFT comparison** with the app for activity entries, documents and notices. Entries this draft narrowed go back to the app's behaviour. Any openness that already exists in the app is left alone because of the freeze and reported as a release blocker.
- **Staff impact script:** read-only, tested here, with its expected output. It lists who gains or loses access and who would be left with none.
- **Example records:** confirm none can reach the app when the draft is accepted.

## 4. Closure

1. **E-04:** let a short deadline pass on its own and see whether the scheduled job acts. If it can't be seen here, E-04 goes back to incomplete and the total drops by one.
2. Update the workbook, functional tracker, defect register and architecture notes.
3. Deliver one consolidated report: all 100 results one by one, automated test results, how the changes combined, rollback evidence, open defects, the staff impact script, and an ACCEPT or HOLD recommendation.
4. Save everything to the draft's history.
