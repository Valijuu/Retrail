# 0003 Share routes as GPX files

Issue: #169. Specs: `/lib/domain/shared_route.sdd`, `/lib/data/gpx/gpx.sdd`, `/lib/features/share_route/share_route.sdd`.

## Context

Riders want to share a ridden route so others can follow it. Following exists only for the rider's own
rides (`launchFollowRoute` takes a reference line). The app is offline, has no account and no server of its own.
A shared file carries real positions, so what it holds and how an incoming file is read both matter.

## Decision

- A route is shared as a **GPX 1.1 file** through the system share sheet. No server, no account, no link: a
  link without a server cannot carry a line of thousands of points.
- The file holds the line, a title and the activity type. No times, speed or elevation.
- It is always the **full, real route**. There is no trimming of start and end: following needs the true
  start, and the rider decides what to share.
- The receiver opens the file in Retrail, sees a preview and follows or saves it. A saved route lives in its own
  table, not in `rides`, so it never counts in stats, history or the map.
- Export is never limited. Import is strict: a streamed read capped at `20` MB, XML events (no tree), no
  DOCTYPE or entities, nesting capped at `16`, at most `200000` points (lines above `20000` are simplified to
  `1` m), every coordinate checked, the title sanitized, values stored only through bound parameters, the
  original file name never used.
- The format reader sits in `lib/data/gpx/` because the domain may not import `package:xml`; the rules about
  the route itself sit in the domain.

## Rejected alternatives

- **Server and community library:** needs accounts, moderation and a privacy policy change. Deferred, a board
  draft.
- **A Retrail-only file format:** nobody else reads it; GPX also lets riders import from other apps.
- **Trimming start and end for privacy:** breaks following, and the rider can choose not to share.
- **A link or a link page:** carries no data without a server.
- **Saving imports as rides:** would change history, stats and the "routes, not rides" count of the map.
- **Tree parsing with the XML library's default handling:** relies on the library for hostile input; the
  event reader with explicit limits and a DOCTYPE rejection does not.
