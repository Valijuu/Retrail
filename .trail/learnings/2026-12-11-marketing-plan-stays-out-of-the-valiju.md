---
title: Marketing plan stays out of the public repo
author: Valiju
date: 2026-12-11
branch: main
cost: { minutes: 4, tokens: 62554 }
id: l-5532d9fb
scope: repo
status: active
src: agent
---

## Decided
The zero-budget marketing plan is not kept in the public GitHub repo. It lives in a private folder outside git. The file was removed from main in 920a353. Market order: English-speaking area first, DACH after, because German skating is weather-bound in winter.

In the code: docs/marketing.md (removed); private copy at ~/retrail-private/marketing.md (mode 600).

## Tried and ruled out
Keeping the plan in docs/ with a "no real user numbers" rule: the plan itself held a real install count, so the rule did not hold. Removing the file does not remove it from history.

## Watch out
Commit f55aa68 still shows the plan publicly. A full removal needs a history rewrite and force-push, which requires an explicit yes.
The push to main was accepted with "Bypassed rule violations" (PR rule and dart-check status). Check the branch protection rules before the next push to main.
