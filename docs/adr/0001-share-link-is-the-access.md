# No accounts: the Share Link is the access

Anyone arriving from a forum post must be able to create and plan a race straight away, so there is no signup. A Race is stored on the server and identified by an unguessable token in its URL (the Share Link). Holding the link grants full edit access. The browser keeps a list of Remembered Races so a lost link doesn't mean a lost race. Accounts may be added later as an optional way to keep races permanently, attached to the same Races rather than replacing the link.

## Consequences

- Races must never be listed or found by sequential ID: no global index, no integer IDs in URLs.
- No database ID of any record reaches the client: not in URLs, forms, data attributes, broadcasts or cookies. IDs are
  shared across every Race, so they reveal how many records exist. Records inside a Race are named instead by a number
  within the Race (Stints) or by a random token (Drivers, Time-of-Day Periods). A token suits records that can be
  deleted: a number can match an old integer ID, and it can be reused after a delete, so a stale link would open the
  wrong record.
- Anyone a link is forwarded to can edit or delete the race. That's accepted in exchange for zero friction.
