# 0005 Statistics screen replaces the Home period columns

Issue: #198. Spec: `/lib/features/stats/stats.sdd`, `/lib/features/home/home.sdd`, `/lib/domain/stats_period.sdd`,
`/lib/domain/activity_group.sdd`, `/lib/domain/stats_buckets.sdd`.

## Context

Home showed week, day and year distance with a stat row for the chosen period. There was no way to look at an
earlier period, no chart, and the totals added ski kilometres to wheel kilometres. Nike Run Club's Activity tab
shows a calmer way: one switch, one big number, bars, paging through periods.

## Decision

- A separate screen `/stats` opened from the Home week card. Home keeps only the current week, named by its group.
- Periods are Week, Month, Year and All (no day). Paging with arrows; a picker on the title.
- Wheels and Snow are separate groups and never added: km for wheels, descent metres for snow. An activity chip
  chooses a group or a single used type; it is hidden when there is only one option.
- Figures come from the values stored with each ride, never from trackpoints. Old snow rides without descent show
  `0` and a hint; nothing is estimated (#97).
- The chart is an own widget, no package. The screen opens fresh each time and stores no choice.
- History gets a fixed date range filter so "Show in History" lists exactly the rides of the period.

## Rejected alternatives

- A fourth tab: the tab bar stays at three, and Home keeps its quick start.
- Linking the choice to the settings: too hidden, needs trips to the settings to look at another activity.
- Tapping a bar to filter: a bar tap already shows its value; stacking nine types in one chart is unreadable.
- A chart package: one simple bar chart does not justify a dependency.
- Remembering the last choice: the Home card decides the start, so a stored choice would contradict it.
