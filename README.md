# QuickBite Food Delivery Operations Analysis

An end-to-end MySQL 8.0 portfolio project analyzing delivery reliability, cancellations, customer experience, and platform revenue for a fictional food delivery service. All records are synthetic.

## Business question

Where, when, and why are deliveries missing the 40-minute promise, how do delays affect ratings and repeat orders, how much revenue is at risk from cancellations, and which operational changes should be prioritized?

## Dataset

The project includes four CSVs covering January through June 2024:

| Table | Rows | Grain and key fields |
|---|---:|---|
| `restaurants` | 220 | One restaurant; city, area, cuisine, commission rate |
| `delivery_partners` | 450 | One partner; city, vehicle type, join date |
| `customers` | 4,600 | One customer; city, signup date, device type |
| `orders` | 17,724 | One order; timestamps, status, value, fees, discount, rating, distance |

## Files

- `01_create_schema_and_load.sql` creates the dedicated `quickbite_da_portfolio` database, tables, loads the CSV files, and checks row counts. It does not drop the existing `quickbite` database.
- `02_analysis_queries.sql` answers all 18 business questions and includes data-quality checks, an enriched orders view, operational analyses, a city scorecard procedure, and an index/`EXPLAIN` comparison.
- `data/` contains the four synthetic CSVs.
- `business_report.docx` summarizes the findings and recommends operational actions.
- `docs/index.html` is a responsive, static dashboard designed for GitHub Pages.

## View the web dashboard

The dashboard is published at [QuickBite Delivery Operations](https://anshuman00002-maker.github.io/Food-sql/) when GitHub Pages deployment is enabled. The `.github/workflows/pages.yml` workflow deploys the `docs/` directory after changes are pushed to `main`. If the site has not appeared yet, check the workflow run in the repository's **Actions** tab and set **Settings > Pages > Build and deployment > Source** to **GitHub Actions** if GitHub requests a publishing source.

The Vercel project uses `vercel.json` to serve `docs/` at the site root, so the dashboard opens directly at [foodssql.vercel.app](https://foodssql.vercel.app/) after Vercel finishes deploying the latest `main` commit.

## Run in MySQL Workbench

Requires MySQL 8.0 or newer. The setup script uses `LOAD DATA LOCAL INFILE`.

1. Open `01_create_schema_and_load.sql` and replace `C:/path/to/data/` in each load statement with the absolute path to this project's `data/` directory. Use forward slashes, including on Windows.
2. Enable `OPT_LOCAL_INFILE=1` for the Workbench connection (Connection > Edit Connection > Advanced > Others). Reconnect after changing the option. If local loading remains unavailable, import each CSV into its matching table with Workbench's Table Data Import Wizard.
3. Run the full setup script. It creates `quickbite_da_portfolio`, a database reserved for this project, and prints a row-count check.
4. Run `02_analysis_queries.sql`. The script recreates its view and stored procedure and safely checks whether the Q18 index already exists.

The setup loader uses `IGNORE` for duplicate primary keys, so rerunning it does not duplicate existing CSV rows. If you edit a CSV after loading it, remove the corresponding rows from the project database before reloading.

## Definitions

- **Delivered GMV:** sum of order value for delivered orders.
- **Platform revenue:** commission on order value plus delivery fee minus discount, for delivered orders only.
- **Delivery time:** minutes between order placement and delivery.
- **Late delivery / SLA breach:** delivery taking more than 40 minutes.
- **Peak period:** 12:00–14:59 and 19:00–21:59.
- **30-day reorder:** a customer places their next order within 30 days of their first delivered order. First orders are limited to those placed by May 31, 2024, to allow the full 30-day follow-up window.

## Skills demonstrated

Data validation, relational joins, views, conditional aggregation, CTEs, date/time analysis, window functions (`ROW_NUMBER`, `NTILE`, `RANK`), customer retention analysis, stored procedures, composite indexing, and reading execution plans.

## Resume bullet

**QuickBite Food Delivery Operations Analysis | MySQL 8.0** — Analyzed 17K+ synthetic food delivery orders across four related tables; built reusable SQL metrics for delivery-time SLAs, cancellation loss, customer ratings, 30-day reorder behavior, and city performance; and used window functions, a stored procedure, and `EXPLAIN` to identify operational priorities.

## Limitations

The dataset is synthetic and spans six months. It does not include weather, partner shift schedules, or restaurant preparation timestamps, so conclusions about delay causes are observational and recommendations should be treated as hypotheses to test.
