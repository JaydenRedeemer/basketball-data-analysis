-- ============================================================================
-- Basketball Performance Analytics: SQL (SQLite)
-- Database: hoops.db   Tables: teams, players, games, player_game_stats
--
-- How to use: open hoops.db in DB Browser for SQLite, go to Execute SQL, then
-- HIGHLIGHT one statement at a time and press Play. Pressing Play with nothing
-- highlighted runs the whole script from the top.
--
-- Sections: 1 profile, 2 audit, 3 clean, 4 analysis, 5 export for Tableau.
-- ============================================================================


-- ---------------------------------------------------------------------------
-- 1. PROFILE THE DATA
-- ---------------------------------------------------------------------------

-- 1. Preview the players table
SELECT * FROM players LIMIT 10;

-- 2. Row count of the raw player_game_stats table
SELECT count (*) AS total_rows FROM player_game_stats;

-- 3. Tallest players (82 inches or taller) with position and salary
SELECT player_name, position, height_in, salary_usd
FROM players
WHERE height_in >= 82
ORDER By salary_usd DESC;


-- ---------------------------------------------------------------------------
-- 2. AUDIT DATA QUALITY
-- ---------------------------------------------------------------------------

-- 4. AUDIT: duplicate player-game rows
SELECT game_id, player_id, count(*) as copies
FROM player_game_stats
GROUP by game_id, player_id
HAVING count(*) > 1;

-- 5. AUDIT: impossible minutes, made shots above attempts, and missing rebounds
SELECT stat_id, game_id, player_id, minutes, fgm, fga, rebounds
FROM player_game_stats
WHERE minutes > 48 or fgm > fga or rebounds is NULL;

-- 6. AUDIT: team point totals that do not match the official game score
SELECT g.game_id, g.home_pts, g.away_pts,
	sum (CASE WHEN s.team_id = g.home_team_id then s.points END) as home_sum,
	sum (CASE WHEN s.team_id = g.away_team_id THEN s.points END) as away_sum
FROM games g
JOIN player_game_stats s on s.game_id = g.game_id
GROUP by g.game_id
HAVING home_sum <> g.home_pts or away_sum<> g.away_pts;


-- ---------------------------------------------------------------------------
-- 3. CLEAN
-- ---------------------------------------------------------------------------

-- 7. CLEAN: view that removes duplicates and impossible rows. Run this ONCE (the IF NOT EXISTS guard makes a re-run harmless)
CREATE VIEW IF NOT EXISTS clean_stats as
WITH ranked as (
	SELECT *, row_number() OVER (
		PARTITION by game_id, player_id ORDER by stat_id) as rn
	FROM player_game_stats)
SELECT stat_id, game_id, player_id, team_id, minutes, points, rebounds, assists, steals, turnovers, fgm, fga, fg3m, fg3a, ftm, fta
From ranked
Where rn = 1 AND minutes <= 48 AND fgm <= fga;

-- 8. CHECK: clean row count
SELECT count (*) FROM clean_stats;


-- ---------------------------------------------------------------------------
-- 4. ANALYSIS
-- ---------------------------------------------------------------------------

-- 9. ANALYSIS: top 10 scorers (minimum 10 games) with points per game and true shooting %
Select p.player_name, t.team_name,
	count(*) as games,
	round(1.0 * sum (s.points) / count (*), 1) as ppg,
	round(1.0 * sum(s.points) / (2 * (sum(s.fga) + 0.44 * sum(s.fta))), 3) as ts_pct
FROM clean_stats s
JOIN players p on p.player_id = s.player_id
JOIN teams t on t.team_id = p.team_id
GROUP	by p.player_id
HAVING count(*) >= 10
ORDER by ppg DESC
LIMIT 10;

-- 10. ANALYSIS: standings with average margin
WITH results as (
	SELECT home_team_id as team_id,
		CASE when home_pts > away_pts then 1 else 0 end as win, home_pts as pts_for, away_pts as pts_against FROM games
	UNION ALL
	SELECT away_team_id,
		CASE when away_pts > home_pts then 1 else 0 end, away_pts, home_pts FROM games)
SELECT t.team_name, count(*) as games, sum (win) as wins,
	count(*) - sum(win) as losses, round(1.0 * sum(pts_for - pts_against) / count(*), 1) as avg_margin
FROM results r join teams t on t.team_id = r.team_id
GROUP by t.team_id
ORDER by wins DESC, avg_margin DESC;

-- 11. ANALYSIS: top scorer on each team (RANK window function)
WITH ps as (
	SELECT p.player_name, t.team_name, 1.0 * sum(s.points) / count(*) as ppg
	FROM clean_stats s
	JOIN players p on p.player_id = s.player_id
	JOIN teams t on t.team_id = p.team_id
	GROUP by p.player_id),
ranked as (	
	SELECT *, rank() over (PARTITION by team_name order by ppg DESC) as rk FROM ps)
SELECT team_name, player_name, round (ppg, 1) as ppg
FROM ranked where rk = 1 ORDER by ppg DESC;

-- 12. ANALYSIS: rolling 5-game scoring average and change vs previous game for one player
SELECT g.game_date, s.points,
	round(avg(s.points) over (order by g.game_date rows BETWEEN 4 PRECEDING and CURRENT row), 1) as last5_avg, s.points - lag(s.points) over (order by g.game_date) as change_vs_prev
FROM clean_stats s
JOIN games g on g.game_id = s.game_id
WHERE s.player_id = 165
ORDER by g.game_date;


-- ---------------------------------------------------------------------------
-- 5. EXPORT FOR TABLEAU
-- ---------------------------------------------------------------------------

-- 13. EXPORT for Tableau: one row per player (save as player_summary.csv)
SELECT p.player_id, p.player_name, t.team_name,
	upper(trim(p.position)) as position, p.salary_usd,
	count(*) as games, sum(s.minutes) as minutes, sum(s.points) as points,
	sum(s.rebounds) as rebounds, sum (s.assists) as assists,
	sum(s.fga) as fga, sum(s.fta) as fta
FROM clean_stats s
JOIN players p on p.player_id = s.player_id
JOIN teams t on t.team_id = p.team_id
GROUP by p.player_id
ORDER by p.player_id;

-- 14. EXPORT for Tableau: one row per player per game (save as game_log.csv)
SELECT g.game_date, p.player_name, t.team_name, opp.team_name as opponent,
	CASE WHEN (s.team_id = g.home_team_id and g.home_pts > g.away_pts)
		or (s.team_id = g.away_team_id and g.away_pts > g.home_pts)
		THEN 'W' ELSE 'L'  end as result,
	s.minutes, s.points, s.rebounds, s.assists, s.fga, s.fta
FROM clean_stats s
JOIN games g on g.game_id = s.game_id
JOIN players p on p.player_id = s.player_id
JOIN teams t on t.team_id = s.team_id
JOIN teams opp on opp.team_id = CASE WHEN s.team_id = g.home_team_id THEN g.away_team_id ELSE g.home_team_id END
ORDER by game_date, p.player_name;
