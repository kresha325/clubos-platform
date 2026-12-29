# ClubOS Architecture — v0.1

## Tenant isolation
Each club owns a `clubs/{clubId}` document and subcollections. Membership is stored at
`clubs/{clubId}/members/{uid}`. Roles are assigned only by trusted backend code.
For efficient club discovery, Cloud Functions maintain
`userMemberships/{uid}/clubs/{clubId}`.

## Public publishing
Anonymous visitors must never read private club records. A trusted publish function
validates and copies explicitly approved content into `publicSites/{slug}`.
Only published projections are publicly readable.

## Child safeguarding
Player records are private by default. Public player projection requires verified
guardian consent, club approval, and explicit visibility. Never expose birth dates,
contact details, guardian details, medical data, or internal notes.

## Planned callable functions
1. `createClub`: validate requester, normalize/uniquify slug, create club and owner membership.
2. `inviteClubMember`: enforce role allowlist and invitation workflow.
3. `publishClubSite`: copy allowlisted public fields into public projection.
4. `setPlayerVisibility`: verify guardian consent and club approval before publishing.

## Next steps
- Firestore Emulator tests for tenant isolation and role escalation.
- Storage rules scoped to club membership and upload paths.
- App Check enforcement before production.
- Auth route guard and registration / password reset flows.
