
/* 
Code Challenge v2.11

1. Data Integrity Checking & Cleanup

Part 1A) Alphabetically list all of the country codes in the continent_map table that appear more than once. 
Display any values where country_code is null as country_code = "FOO" and make this row appear first 
in the list, even though it should alphabetically sort to the middle. Provide the results of this query as your answer.

Part 1B) For all countries that have multiple rows in the continent_map table, delete all multiple records leaving 
only the 1 record per country. The record that you keep should be the first one when sorted by the continent_code 
alphabetically ascending. Provide the query/ies and explanation of step(s) that you follow to delete these records.
*/ 

/* PART 1A */
-- Identigying duplicate rows
WITH country_row_details AS (
	SELECT CASE WHEN country_code = '' THEN 'F00' ELSE country_code END AS country_code,
		continent_code,
		ROW_NUMBER() OVER (PARTITION BY country_code ORDER BY continent_code ASC) AS country_row,
        country_code = '' AS no_country_code
	FROM braintree_challenge.continent_map
)
-- these are the ones we will delete, 13 rows in total
SELECT country_code, 
	continent_code
FROM country_row_details
WHERE country_row >= 2 OR no_country_code
ORDER BY no_country_code DESC, country_code ASC, continent_code ASC
;

/* PART 1B */
-- steps to delete rows from continent_map table
-- 1. create new of continent_map table
CREATE TABLE braintree_challenge.continent_map_new AS (
	SELECT *
	FROM braintree_challenge.continent_map
);
-- 2. delete the rows we identified 
/* wait, there is no unique ID so we can't delete with...
DELETE FROM braintree_challenge.continent_map_new 
WHERE ...
*/
-- so instead we use the conditions to overwrite the table
DROP TABLE IF EXISTS braintree_challenge.continent_map_new;
CREATE TABLE braintree_challenge.continent_map_new AS (
	SELECT country_code,
		continent_code
	 FROM (
		SELECT CASE WHEN country_code = '' THEN 'F00' ELSE country_code END AS country_code,
			continent_code,
			ROW_NUMBER() OVER (PARTITION BY country_code ORDER BY continent_code ASC) AS country_row,
			country_code = '' AS no_country_code
		FROM braintree_challenge.continent_map
	) row_details
	WHERE country_row = 1 AND no_country_code = 0

);

-- 3. veryify the rows have been deleted, yep 13 less rows
SELECT * FROM continent_map_new;

SELECT COUNT(country_code) 
FROM continent_map;

SELECT COUNT(country_code) 
FROM continent_map_new;




/*
2. List the countries ranked 10-12 in each continent by the percent of year-over-year growth descending from 2011 to 2012.

The percent of growth should be calculated as: ((2012 gdp - 2011 gdp) / 2011 gdp)

The list should include the columns:

rank
continent_name
country_code
country_name
growth_percent
*/

-- first create the new gdp fields we will use in the percent growth calc
WITH country_gdp_by_year AS ( 
	SELECT country_code, 
		MIN(CASE WHEN year = 2012 THEN gdp_per_capita END) AS gdp_2012,
		MIN(CASE WHEN year = 2011 THEN gdp_per_capita END) AS gdp_2011
	FROM per_capita
	GROUP BY country_code
)
-- then we do all of the joins to get the names, calculate the growth proportion, and rank the countries
, ranked_countries AS ( 
	SELECT RANK() OVER (PARTITION BY continents.continent_name ORDER BY ROUND((gdp_2012 - gdp_2011) / gdp_2011,4) DESC) AS ranked,
		continents.continent_name,
		country_gdp_by_year.country_code, 
		countries.country_name,
		ROUND((gdp_2012 - gdp_2011) / gdp_2011,4) AS growth_proportion
	FROM country_gdp_by_year
	LEFT JOIN countries ON countries.country_code = country_gdp_by_year.country_code 
	LEFT JOIN continent_map_new ON continent_map_new.country_code = country_gdp_by_year.country_code
	LEFT JOIN continents ON continent_map_new.continent_code = continents.continent_code
    WHERE continents.continent_name IS NOT NULL 
 )
 
 -- and finally, we rename the rank column, filter to 10-12, and format the growth proprotion into a percent
 SELECT ranked as "rank",
	continent_name,
    country_code,
    country_name,
    CONCAT(ROUND(growth_proportion*100,2),'%') AS growth_percent
 FROM ranked_countries
 WHERE ranked_countries.ranked BETWEEN 10 AND 12
 ORDER BY continent_name, "rank"  DESC;
 
 
 
/*
3. For the year 2012, create a 3 column, 1 row report showing the percent share of gdp_per_capita for the following regions:

(i) Asia, (ii) Europe, (iii) the Rest of the World. Your result should look something like

Asia	Europe	Rest of World
25.0%	25.0%	50.0%
*/

SELECT CONCAT(ROUND(SUM((CASE WHEN continent_name = 'Asia' THEN continent_total_gdp END)) / SUM(continent_total_gdp),3)*100,"%") AS "Asia",
	CONCAT(ROUND(SUM((CASE WHEN continent_name = 'Europe' THEN continent_total_gdp END)) / SUM(continent_total_gdp),3)*100,"%") AS "Europe",
	CONCAT(ROUND(SUM((CASE WHEN continent_name NOT IN ('Asia','Europe') OR continent_name IS NULL THEN continent_total_gdp END)) / SUM(continent_total_gdp),3)*100,"%") AS "Rest of the World"
FROM (
	SELECT continents.continent_name, 
		SUM(per_capita.gdp_per_capita) AS continent_total_gdp
	FROM per_capita
	LEFT JOIN continent_map_new ON continent_map_new.country_code =  per_capita.country_code
	LEFT JOIN continents ON continents.continent_code = continent_map_new.continent_code
	WHERE per_capita.year = 2012
	GROUP BY continents.continent_name
) continent_gdp_2012;

/*
4a. What is the count of countries and sum of their related gdp_per_capita values for the year 2007 
where the string 'an' (case insensitive) appears anywhere in the country name?
*/

SELECT COUNT(country_name) AS an_countries, 
	ROUND(SUM(gdp_per_capita),2) AS an_GDP
FROM per_capita
LEFT JOIN countries ON per_capita.country_code = countries.country_code
WHERE year = 2007 AND country_name LIKE '%an%';


/*
4b. Repeat question 4a, but this time make the query case sensitive.
*/

SELECT COUNT(country_name) AS an_countries, 
	ROUND(SUM(gdp_per_capita),2) AS an_GDP
FROM per_capita
LEFT JOIN countries ON per_capita.country_code = countries.country_code
WHERE year = 2007 AND country_name LIKE BINARY '%an%'; -- add BINARY to make it case sensitive

/*
5. Find the sum of gpd_per_capita by year and the count of countries for each year that have non-null gdp_per_capita 
where (i) the year is before 2012 and (ii) the country has a null gdp_per_capita in 2012. Your result should have the columns:

year
country_count
total
*/

SELECT year,
	COUNT(country_code) AS country_count,
    ROUND(SUM(gdp_per_capita),2) AS total
FROM per_capita
WHERE year < 2012 -- years before 2012 
	AND gdp_per_capita IS NOT NULL -- must have gdp in year
    AND country_code NOT IN -- no gdp in 2012 
		(SELECT DISTINCT country_code FROM per_capita WHERE year = 2012)
GROUP BY year
ORDER BY year;


/*

6. All in a single query, execute all of the steps below and provide the results as your final answer:

a. create a single list of all per_capita records for year 2009 that includes columns:

continent_name
country_code
country_name
gdp_per_capita

b. order this list by:

continent_name ascending
characters 2 through 4 (inclusive) of the country_name descending

c. create a running total of gdp_per_capita by continent_name

d. return only the first record from the ordered list for which each continent's running total of gdp_per_capita meets or exceeds $70,000.00 with the following columns:

continent_name
country_code
country_name
gdp_per_capita
running_total

*/

-- this thing would be a lot better if I could use QUALIFY to filter on window functions!! subqueries on subqueries ew
SELECT continent_name,
	country_code,
	country_name,
	gdp_per_capita,
	running_total
FROM (
	SELECT continent_name,
		country_code,
		country_name,
		gdp_per_capita,
		running_total,
		RANK() OVER(PARTITION BY continent_name ORDER BY running_total ASC) AS first_above_70k -- step d (part2)
	FROM (
		SELECT continents.continent_name,
			per_capita.country_code,
			countries.country_name,
			per_capita.gdp_per_capita,
			SUM(per_capita.gdp_per_capita) OVER(PARTITION BY continent_name ORDER BY SUBSTRING(country_name,2,4) DESC) AS running_total -- step c
		FROM per_capita
		LEFT JOIN countries ON countries.country_code = per_capita.country_code
		LEFT JOIN continent_map_new ON continent_map_new.country_code = per_capita.country_code
		LEFT JOIN continents ON continents.continent_code = continent_map_new.continent_code
		WHERE per_capita.year = 2009 AND continents.continent_name IS NOT NULL
		ORDER BY continents.continent_name ASC, SUBSTRING(country_name,2,4) DESC -- step b
	) AS country_run_total
	WHERE running_total >= 70000 -- step d
) AS ranked
WHERE first_above_70k = 1
; 

