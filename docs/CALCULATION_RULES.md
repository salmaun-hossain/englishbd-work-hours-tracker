# Calculation rules

Elapsed time is calculated from UTC milliseconds. Reports use the device reporting timezone and split shifts at local midnight, unpaid break boundaries, and the selected interval. Preceding segments establish daily and weekly overtime totals for partial-range reporting. Weeks start Monday in this build.

Unpaid breaks reduce paid duration. Paid breaks count toward regular and overtime thresholds. Per-job paid time advances both counters. A paid interval qualifies for overtime after either enabled threshold, with a single overtime allocation. A zero threshold disables the corresponding rule. Rows are sorted by segment start and shift ID for deterministic allocation. Rate and threshold snapshots are taken at clock-in or manual creation.

Hourly rates are in currency minor units and multipliers in thousandths. The calculator sums exact integer numerators and rounds half up to the minor unit at the currency-total level. Export segment amounts round individually and can differ from aggregated amounts. Reports keep currencies separate. Amounts are estimated gross earnings.
