# Basketball Performance Analytics

An end-to-end analysis of a messy basketball dataset: audited and cleaned in Excel and SQL, then published as an interactive Tableau dashboard that ranks scorers, compares efficiency against pay, and tracks a player's form across a season.

![Dashboard](screenshots/dashboard.png)

**[View the live dashboard on Tableau Public](https://public.tableau.com/views/HardwoodAnalytics/PacificHoopsLeaguePlayerPerformance?:language=en-US&:sid=&:redirect=auth&:display_count=n&:origin=viz_share_link)**

I built this as a self-directed practice project to work through the full analyst workflow on a single dataset: profiling data quality, cleaning it reproducibly, validating the result against a source of truth, and communicating the findings visually. The data is fictional and was generated for this project, so the league, teams and players are not real.

## Business questions

- Who are the league's top scorers, and how efficiently do they score?
- How does scoring efficiency relate to salary across the league?
- How does one player's scoring trend over the season?
- Can the player-level records be trusted? Do they reconcile to the official game scores?

## The dataset

Four related tables: **10 teams**, **80 players**, **90 games** and **1,369 player-game records** (one row per player per game, with minutes, points, rebounds, assists, shooting splits and more).

## Data quality audit

The raw records contained deliberate problems of the kind found in real operational data. Each was detected with a query, then handled explicitly.

| Issue | Count | Handling |
|---|---|---|
| Duplicate player-game rows | 6 | Kept the first occurrence of each player and game, dropped the rest |
| Impossible minutes (99, 148 and 320, against a 48-minute game) | 3 | Excluded |
| Made shots greater than attempted shots | 2 | Excluded |
| Inconsistent position labels in the player table (for example `sf`, `PG `, ` C`) | 6 | Standardized with `UPPER(TRIM())` |
| Missing rebound values | 4 | Left blank rather than filled with zero |
| Missing salary | 1 | Left blank rather than estimated |

The cleaned set holds **1,358 of 1,369 records**, exposed through a reusable SQL view so every downstream query starts from the same trusted data.

### Reconciliation against official scores

I checked each team's summed player points against the official game score. In the raw data, **6 games did not match**, and all 6 traced back to the duplicate rows. After cleaning, those 6 reconcile.

The check also exposed a flaw in my own method: excluding the 5 rows with impossible minutes or shot counts also removed their valid points, which leaves **5 other games slightly short** of the official score. The better approach is to keep those rows and blank only the bad field, which would retain 1,363 records. I documented the limitation instead of hiding it.

## Approach

**Excel**
- Loaded the data into named tables and standardized labels with `XLOOKUP` and `UPPER(TRIM())`.
- Built PivotTables, a PivotChart, a slicer and data bars for exploring scorers.
- Added a Notes sheet with a cleaning log, metric definitions, and live check formulas that confirm row counts and data rules.

**SQL (SQLite)**
- Audited duplicates, impossible values and reconciliation with `JOIN`, `GROUP BY` and `HAVING`.
- Built the `clean_stats` view using a CTE and `ROW_NUMBER()` to de-duplicate.
- Used window functions for the per-team top scorer (`RANK`) and a rolling 5-game scoring average (`AVG() OVER`).
- Built standings with `UNION ALL` and exported the summary tables that feed Tableau.

**Tableau Public**
- Created calculated fields for points per game and true shooting percentage.
- Built three linked views: top 10 scorers, efficiency against pay (bubble size is salary, color is position, with league-average reference lines), and a 5-game moving-average trend with a single-player selector.

**Metric definitions**
- Points per game = total points / games played
- True shooting % = points / (2 x (field goal attempts + 0.44 x free throw attempts))

## Key results

Computed on the cleaned data:

- League average of **14.7 points per game**
- Top scorers: **Elijah Banks (23.8)**, **Reggie Nakamura (23.4)** and **Darius Delgado (23.0)**
- **Irvine Comets** lead the standings at 11-7

## Reproduce it

1. Open `data/hoops.db` in DB Browser for SQLite.
2. Run `hardwood_queries.sql` one highlighted statement at a time, since each statement is separate.
3. Open `Hardwood_Analytics.xlsx` to see the workbook, pivots and Notes sheet.
4. The Tableau dashboard reads `data/player_summary.csv` and `data/game_log.csv`, both exported from the SQL queries.

## Limitations and next steps

- Fix the exclusion rule so only the invalid field is blanked and the valid points are kept, which would make every game reconcile.
- Rebuild the cleaning and checks as a repeatable Python (pandas) pipeline with automated assertions.
- Add a team-level view to the dashboard, such as pace and offensive and defensive splits.
- The salary comparison uses a single average per player and does not control for minutes played.

## Repository contents

```
.
├── README.md
├── hardwood_queries.sql        All SQL: audits, clean view, analysis, exports
├── Hardwood_Analytics.xlsx     Workbook with pivots and the Notes sheet
├── data/                       Source tables, the SQLite database, and Tableau inputs
└── screenshots/                Dashboard image
```
