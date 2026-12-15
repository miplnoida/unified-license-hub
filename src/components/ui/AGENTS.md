# UI controls

- `Input` rejects plus insertion on numeric controls (`type="number"` or numeric/decimal input mode), composing caller handlers and preserving telephone/text and configured negative rules — so individual screens cannot omit the numeric safeguard.
- Account password fields without an existing visibility control use `PasswordInput`; keep visibility local, retain input refs and validation, and never submit or alter the value when toggled. Leave masked service-key controls separate.
