## Changes on approval

### 1. Who may respond to a request

- Only an institution user holding the `returns.respond` membership capability (with entitlement) for the filing's institution may respond. Super Administrator keeps access as today.
- The returns staff path is removed: staff holding `returns_management.create` can no longer respond. This replaces "or returns staff rights as today" wherever the plan says it.
- The alternative (staff responding "on behalf of the institution" with a flag and reason) is not built: nothing records offline responses today. It can be added later as its own change.
- Screen: the response box on the staff filing page (`FilingDetail.tsx`) is shown only to a Super Administrator; other staff see the request and its status without a response box. The institution filing page is unchanged apart from the kind and capability rules already planned.
- Verification adds: returns staff with create permission refused; institution user with respond accepted; Super Administrator accepted.

### 2. RET-11 pre-acceptance query

- `verify-fix04.sql` opens with a clearly labelled, read-only section "RUN BEFORE ACCEPTING — staff who would lose decisions under RET-11". It lists each staff account holding `returns_management.review` or `.approve` together with the institutions that have filings where `regulatory_scope_allows` returns false for them. It changes nothing and can be run on its own against the app.

### 3. Follow-up RET-16

- The review note records follow-up item RET-16: periods past their due date with no filing opened are not counted by the filing queue or the supervisory dashboard counters. Not changed in this fix.
