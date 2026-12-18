# Change Aisha Greenaway-Cole’s email safely

## Requested result
Replace `aisha.greenaway-cole@qa.olras.invalid` with `aisha.greenaway-cole@yopmail.com` on the existing account, without creating another user or changing her password, Primary User access, roles or Emerald Isle records.

## Confirmed constraint
The existing profile is registered internally as a QA identity. The current managed-account email command rejects changes between a QA-pattern address and a non-QA-pattern address; the requested address is not a QA-pattern address. The QA replacement command only permits destinations ending in `@qa.olras.invalid`. No account change has been made.

## Implementation order
1. Check the sign-in account and destination uniqueness again before writing; capture original values in the private Emerald Isle inventory.
2. Implement a narrowly authorised exception for this registered presentation identity and this exact destination through the managed-account command. Keep existing caller authority checks and require the durable QA registration. Do not classify the entire destination domain as QA or loosen other accounts’ protections.
3. Test both acceptance of this exact change and refusal for unrelated accounts or addresses. Verify that notification suppression remains in force for this identity and that the change sends no confirmation, setup or notification email. Stop if any mail path cannot safely be withheld.
4. Obtain separate approval to deploy the exact managed-account function change before using it on the website. Plan approval does not publish or deploy it.
5. After deployment approval, use the authorised command to update sign-in and profile together on the same user. Preserve the QA registry, password, roles and memberships. Record rollback to the original address through the same authorised command.
6. Verify the new address in the website’s user listing and confirm existing institution access. Verify fresh sign-in only if the existing credentials are securely available; otherwise report that check as outstanding.

## Technical scope
The exception must be tied to user `c4a8a2ff-e2d2-4b69-acde-9ba20be331ec` and the exact old/new addresses, not to a global domain allow-list. Keep the existing compensation behaviour if profile update fails. No direct edits to authentication rows, schema changes, shared role changes, external emails or changes to AML/CFT are included.
