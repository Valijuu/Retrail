# 0006 Wheel pickers for every date filter

Issue: #203. Spec: `/lib/core/widgets/widgets.sdd`, `/lib/features/history/history.sdd`,
`/lib/features/history_map/history_map.sdd`, `/lib/features/share_route/share_route.sdd`,
`/lib/features/stats/stats.sdd`.

## Context

The date filters looked different in every place: History and the saved routes had a year dropdown and two month
dropdowns, the statistics a tall calendar sheet (#198). Each dropdown change filtered at once, so the list and the
map reloaded while the rider was still choosing.

## Decision

- One shared wheel picker (columns, highlighted centre row, Cancel and Confirm) for every date filter.
- History, map and saved routes show the period as one row; the sheet has From/To tiles over Month | Year wheels,
  "All" first in the year wheel. The filter model stays as it is (one year, one month range); From <= To is kept by
  carrying the other side along.
- The period applies on Confirm only; the other filters still apply live.
- The statistics title picker becomes the same wheel: Week | Year (ISO week with its date span), Month | Year, Year;
  the period column always comes first, as in History.
- Sort and activity stay chips, the statistics activity sheet stays: they are choices, not dates, and a wheel
  cannot multi-select.

## Rejected alternatives

- Keeping the week calendar from #198: clearer per day, but it looked unlike every other filter; the week row shows
  its date span, so the week stays recognisable.
- Wheels inline in the filter sheet: every turn would reload list and map, and four columns do not fit the width.
- A picker package: `ListWheelScrollView` covers it.
- Separate years for From and To: the filter model knows one year; a cross-year range would change the data model.
