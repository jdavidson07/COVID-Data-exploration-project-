/* 
COVID 19 Data exploration - 21/12/2026

Skills used: Joins, CTE's, Temp Tables, Windows Functions, Aggregate Functions, Creating Views, Converting Data Types

*/

-- Quick look at the raw death data (countries only)

SELECT *
FROM CVProject..CovidDeaths
WHERE continent IS NOT NULL
ORDER BY 3, 4;


-- Primary information from all countries 

SELECT location, date, total_cases, new_cases, total_deaths, population
FROM CVProject..CovidDeaths
WHERE continent IS NOT NULL
ORDER BY 1, 2;


-- Total Cases vs Total Deaths as Death Percentage 
-- Shows the likelihood of dying if you contract covid in your country

SELECT location, date, total_cases,total_deaths,
CAST(total_deaths AS float) / NULLIF(CAST(total_cases AS float), 0) * 100 AS DeathPercentage
FROM CVProject..CovidDeaths
WHERE location = 'United States'
  AND continent IS NOT NULL
ORDER BY 1, 2;

  
-- Total Cases vs Population
-- Shows what percentage of the population was infected with Covid

SELECT location, date, population,total_cases,
CAST(total_cases AS float) / NULLIF(CAST(population AS float), 0) * 100 AS PercentPopulationInfected
FROM CVProject..CovidDeaths
WHERE continent IS NOT NULL
AND location = 'United Kingdom'
ORDER BY 1, 2;

-- Countries with Highest Infection Rate compared to Population

SELECT location, population,
MAX(total_cases) AS HighestInfectionCount,
MAX(CAST(total_cases AS float) / NULLIF(CAST(population AS float), 0)) * 100 AS PercentPopulationInfected
FROM CVProject..CovidDeaths
WHERE continent IS NOT NULL
GROUP BY location, population
ORDER BY PercentPopulationInfected DESC;


-- Countries with Highest Death Count per Population

SELECT location,
MAX(TRY_CONVERT(bigint, total_deaths)) AS TotalDeathCount
FROM CVProject..CovidDeaths
WHERE continent IS NOT NULL
GROUP BY location
ORDER BY TotalDeathCount DESC;

-- Showing continents with the highest death count


SELECT location,
MAX(TRY_CONVERT(bigint, total_deaths)) AS TotalDeathCount
FROM CVProject..CovidDeaths
WHERE NULLIF(LTRIM(RTRIM(continent)), '') IS NULL
  AND location NOT IN ('World', 'European Union', 'International')
  AND location NOT LIKE '%income%'
GROUP BY location
ORDER BY TotalDeathCount DESC;


-- GLOBAL NUMBER RESULT 

SELECT SUM(TRY_CONVERT(float, new_cases)) AS total_cases,
SUM(TRY_CONVERT(float, new_deaths)) AS total_deaths,
SUM(TRY_CONVERT(float, new_deaths)) / NULLIF(SUM(TRY_CONVERT(float, new_cases)), 0) * 100 AS DeathPercentage
FROM CVProject..CovidDeaths
WHERE NULLIF(LTRIM(RTRIM(continent)), '') IS NOT NULL;



-- Total Population vs Vaccinations
-- Shows the cumulative number of vaccine doses administered in each country over time


Select dea.continent, dea.location, dea.date, dea.population, vac.new_vaccinations
, SUM(CONVERT(int,vac.new_vaccinations)) OVER (Partition by dea.Location Order by dea.location, dea.Date) as RollingPeopleVaccinated
--, (RollingPeopleVaccinated/population)*100
From CVProject..CovidDeaths dea
Join CVProject..CovidVaccinations vac
	On dea.location = vac.location
	and dea.date = vac.date
where dea.continent is not null 
order by 2,3


-- Using a CTE to perform a calculation on the PARTITION BY in the previous query
-- Shows cumulative doses as a percentage of population 

WITH PopvsVac (Continent, Location, Date, Population, New_Vaccinations, RollingDosesAdministered)
AS(SELECT dea.continent, dea.location, dea.date, dea.population,
vac.new_vaccinations,
SUM(COALESCE(TRY_CONVERT(bigint, vac.new_vaccinations), 0)) OVER (
PARTITION BY dea.location
ORDER BY dea.date
ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) 
AS RollingDosesAdministered
FROM CVProject..CovidDeaths dea
    JOIN CVProject..CovidVaccinations vac
        ON dea.location = vac.location
       AND dea.date = vac.date
WHERE dea.continent IS NOT NULL)

SELECT Continent, Location, Date, Population, New_Vaccinations, RollingDosesAdministered,
CAST(RollingDosesAdministered AS float) / NULLIF(CAST(Population AS float), 0) * 100 AS DosesPer100People
FROM PopvsVac
ORDER BY Location, Date;



-- Creating a Temp Table to perform a calculation on the PARTITION BY in the previous query

DROP TABLE IF EXISTS #PercentPopulationVaccinated;
CREATE TABLE #PercentPopulationVaccinated
(
    Continent nvarchar(255),
    Location nvarchar(255),
    Date date,
    Population float,
    New_vaccinations float,
    RollingDosesAdministered float
);

INSERT INTO #PercentPopulationVaccinated
SELECT dea.continent, dea.location,
TRY_CONVERT(date, dea.date, 103),
TRY_CONVERT(float, dea.population),
TRY_CONVERT(float, vac.new_vaccinations),
SUM(COALESCE(TRY_CONVERT(float, vac.new_vaccinations), 0)) OVER (
PARTITION BY dea.location
ORDER BY TRY_CONVERT(date, dea.date, 103)
ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
FROM CVProject..CovidDeaths dea
JOIN CVProject..CovidVaccinations vac
    ON dea.location = vac.location
   AND dea.date = vac.date
WHERE NULLIF(LTRIM(RTRIM(dea.continent)), '') IS NOT NULL;

SELECT Continent, Location, Date, Population, New_vaccinations, RollingDosesAdministered, RollingDosesAdministered / NULLIF(Population, 0) * 100 AS DosesPer100People
FROM #PercentPopulationVaccinated
ORDER BY Location, Date;
GO

SELECT TOP 20 date
FROM CVProject..CovidDeaths
WHERE date IS NOT NULL;


-- Creating a View to store data for later visualizations

CREATE OR ALTER VIEW PercentPopulationVaccinated AS
SELECT dea.continent, dea.location, dea.date, dea.population, vac.new_vaccinations,
SUM(COALESCE(TRY_CONVERT(bigint, vac.new_vaccinations), 0)) OVER (
PARTITION BY dea.location
ORDER BY dea.date
ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS RollingDosesAdministered,
CAST(SUM(COALESCE(TRY_CONVERT(bigint, vac.new_vaccinations), 0)) OVER (
PARTITION BY dea.location
ORDER BY dea.date
ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS float) / NULLIF(CAST(dea.population AS float), 0) * 100 AS DosesPer100People
FROM CVProject..CovidDeaths dea
JOIN CVProject..CovidVaccinations vac
    ON dea.location = vac.location
   AND dea.date = vac.date
WHERE dea.continent IS NOT NULL;
GO
