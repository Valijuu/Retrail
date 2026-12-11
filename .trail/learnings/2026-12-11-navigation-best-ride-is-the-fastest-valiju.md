---
title: "Navigation best ride is the fastest of the same activity, unlike the History map"
author: Valiju
date: 2026-12-11
branch: fix/navigation-owner-decisions
cost: { minutes: 216, tokens: 1013350 }
id: l-2c2918b5
scope: repo
status: active
replaces: l-1d59ba18
src: agent
touches:
  - lib/domain/best_splits.dart
  - lib/navigation/best_ride_loader.dart
  - lib/navigation/navigation_session.dart
  - lib/domain/best_splits.sdd
---

## Decided
Since 2026-12-11 (owner, #212) the announcements compare only with rides of the follow's own activity, exact match (longboard and skateboard differ; ActivityGroup wheels/snow was too wide for a time). The original counts for any activity when its `typ` is null. The rest is as before: original or complete follow (coverage 0.9+), fastestFirst, in the follow's own direction. The History map's best time is unchanged and still ranks every ride, so map and announcements may name different best rides on purpose (ADR 0003 follow-up). The follow's activity is read from rideTrackingStateProvider at session start; it is set in the same emit as isTracking, so it is never stale.

## Tried and ruled out
The same best ride as the map for every activity (decision of 2026-12-01): on a test ride a faster ride of another activity made every gap "more than a minute".

## Watch out
A ride's direction is still not stored and is read from its trackpoints. Follows with no or an unknown `typ` never compete (only the original gets the null exception). The session trace line "planner: ..." ends with how many rides of the group are of another activity.
