# Heart rate page

`lib/src/google_health/heart_rate_page.dart` shows the live pulse on top and,
under an interval switch, the pulse of a day, a week or a month. The layout
follows the Google Health heart rate detail: the longer the interval, the more
the data is summed up.

## The three intervals

| Interval | Shows | Widget |
|----------|-------|--------|
| Day | The minute curve, 24 / 12 / 6 h window, two fingers zoom down to 30 min and pan | `HeartRateDayView` + `HeartRateDayContent` |
| Week | Monday to Sunday, one bar per day from the day's lowest to its highest bpm | `HeartRatePeriodView` + `HeartRateRangeChart` |
| Month | A calendar month of the same bars, two fingers zoom down to seven days and pan | the same |

- The page opens on Day. The interval is not remembered: the switch always
  starts an interval at now.
- Above the bars stand Ø / Min / Max over every sample of the period (a day
  with few samples weighs less than a full one) and the mean resting heart rate
  of the period's days, when the health archive has any.
- A bar is split at the "elevated" zone threshold, accent below and violet from
  there on, the same two colours as the day's curve. A day without samples
  leaves a gap; a day whose samples all read the same still gets a 2 bpm bar.
- A tap on a bar opens that day in the day view. Holding or scrubbing a bar
  reads out its span, mean and date. The tooltip is kept inside the chart box,
  because `InkPanel` clips whatever a chart draws outside of it.
- The pager steps by day, week or month and never past the running one.
  `HeartRatePeriod` builds every edge from the calendar date, not by adding a
  `Duration`, so a week with a daylight saving change still starts at midnight.

## Where a week or month comes from

`HeartRatePeriodSource` reads the minute samples of the period from
`IntradayPulseStore` (the phone keeps 90 days, `docs/HEALTH_HISTORY.md`) and
`PulseDaySummaries` sums them up per local day. A period that starts before the
store's first day and has nothing stored is fetched from the account
(`PulseSync.fetchBetween`), not stored. Each period read stays in memory for
the life of the process, so paging back is instant; it is read again behind the
remembered copy.

**Health Connect is not read for a week or month.** The day view asks it for
24 hours and gets a sample every few seconds; a month of that is several
hundred thousand records for thirty bars. The store already holds what Health
Connect delivered, one point per minute, because the service and the day view
merge every read into it.

The live samples the band is streaming are left out of the bars: they reach the
store within the minute, and the running day is one bar among many.
