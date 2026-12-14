# Movie Rental Data Warehouse

Data Warehousing course project.
In this project we take the OLTP database of a movie rental company (sakila) and build a data warehouse from it. We chose 3 business questions, and for each question we built a fact table with its dimensions. The ETL is done in Python (pandas), then we check the data quality and make charts.

## Project files

- `sql/00_import_sakila.sql` : the source database (sakila) with the data
- `sql/01_create_dw.sql` : creates the data warehouse tables (sakila_dw)
- `notebooks/1_explore_data.ipynb` : looking at the source data (EDA)
- `notebooks/2_etl.ipynb` : Extract, Transform, Load
- `notebooks/3_data_quality.ipynb` : data quality rules
- `notebooks/4_charts.ipynb` : answers of the 3 questions and the charts
- `charts/` : the charts (png)
- `diagram/` : the EER diagram and the star schema

## How to run

1. Open `sql/00_import_sakila.sql` in MySQL Workbench and run it. It creates the sakila source database with all the data.
2. Open `sql/01_create_dw.sql` in MySQL Workbench and run it. It creates an empty database `sakila_dw`.
3. Install the libraries:
   ```
   pip install pandas sqlalchemy pymysql matplotlib
   ```
4. In each notebook change the password if your MySQL password is not `root`.
5. Run the notebooks in order: 1, 2, 3, 4.

---

## 1. Introduction

The sakila database is an OLTP system. It is made for the daily work of the company: adding customers, renting films, taking payments. The tables are normalized (3NF) so there is no repeated data and inserts and updates are fast. But for reports it is hard to use. For example to get "revenue by month" or "rentals by customer country" we need to join many tables (payment, rental, customer, address, city, country ...) and work on the dates every time.

A data warehouse is made for analysis. We organize the data around business processes in fact tables, and we put the descriptions (who, what, where, when) in dimension tables. This is a star schema. It has less joins, it is easy to understand and the queries for reports are simple.

| | OLTP (sakila) | Data Warehouse (sakila_dw) |
|---|---|---|
| Purpose | daily transactions | analysis and reports |
| Design | normalized, 16 tables | star schema, 3 facts + 5 dimensions |
| Queries | insert / update one row | read and sum many rows |
| Keys | operational ids | surrogate keys |
| History | current data | data over time with a date dimension |

## 2. Business Questions

We chose 3 questions from the assignment list. Each question is answered by its own fact table.

| # | Question | Why it is important |
|---|---|---|
| 1 | Which films are rented most frequently? | to know which films are popular, so the company can buy more copies of them and less of films that nobody rents |
| 2 | How does revenue change by month, quarter or year? | to see the trend of the business and the busy and slow periods, for planning and budgets |
| 3 | Which cities or countries generate the highest customer activity? | to know where the customers are, for marketing and for deciding where to focus or open new stores |

### Which fact answers each question

| Question | Fact table | Measure | Main dimension | Other dimensions |
|---|---|---|---|---|
| 1. Most rented films | fact_rental | rental_count | dim_film | dim_date, dim_customer, dim_store, dim_staff |
| 2. Revenue over time | fact_payment | amount | dim_date | dim_customer, dim_film, dim_store, dim_staff |
| 3. Customer activity by location | fact_customer_activity | rentals, payments, revenue | dim_customer (city, country) | dim_date (month) |

## 3. Dimensional Model Design

### 3.1 Selected Business Processes

1. **Renting a film** (table `rental`): a customer takes a copy of a film from a store. Used for question 1.
2. **Paying** (table `payment`): a customer pays money for a rental. Used for question 2.
3. **Customer rental activity**: how active every customer is in every month (rentals and payments together). Used for question 3.

### 3.2 Fact Tables

**Fact 1: fact_rental** (question 1)

| Item | Value |
|---|---|
| Business process | film rental |
| Grain | one row for each rental (one copy of a film rented by one customer) |
| Measures | rental_count (always 1), rental_days, is_returned, is_late |
| Dimensions | dim_date (rental date and return date), dim_customer, dim_film, dim_store, dim_staff |
| Rows | 16,044 |

**Fact 2: fact_payment** (question 2)

| Item | Value |
|---|---|
| Business process | payment |
| Grain | one row for each payment |
| Measures | amount |
| Dimensions | dim_date (payment date), dim_customer, dim_film, dim_store, dim_staff |
| Degenerate dimension | rental_id |
| Rows | 16,044 |

**Fact 3: fact_customer_activity** (question 3)

| Item | Value |
|---|---|
| Business process | customer rental activity |
| Grain | one row for each customer in each month |
| Measures | rentals, payments, revenue, late_returns |
| Dimensions | dim_customer, dim_date (first day of the month) |
| Type | periodic snapshot / summary fact, it is built from the rental and payment data |
| Rows | 2,466 |

### 3.3 Dimension Tables

| Dimension | Main attributes | Source OLTP tables | Purpose |
|---|---|---|---|
| dim_date | date_key (20050524), full_date, day_name, month, quarter, year, is_weekend | made from rental_date, return_date, payment_date | analysis over time (question 2) |
| dim_customer | full_name, email, active, district, city, country, create_date | customer, address, city, country | who rents and where he lives (question 3) |
| dim_film | title, category, language, rating, release_year, length, rental_duration, rental_rate, replacement_cost | film, film_category, category, language | what is rented (question 1) |
| dim_store | address, city, country, manager_name | store, address, city, country, staff | where the rental happened |
| dim_staff | full_name, email, store_id, active | staff | who processed the rental / payment |

**Shared (conformed) dimensions:** dim_date and dim_customer are used by all 3 facts. dim_film, dim_store and dim_staff are shared by fact_rental and fact_payment. So the facts can be compared with the same filters.

**Star, snowflake or hybrid?**
We used a **star schema**. City and country are put inside dim_customer and dim_store, and category and language are inside dim_film (in this data every film has only one category). So every fact needs only one join to each dimension and the queries are simple. We did not use a snowflake because the location and category tables are small and joining them again every time is not needed.

Every dimension has a surrogate key (customer_key, film_key, ...) and keeps the original id (customer_id, film_id, ...) so we can trace the row back to the OLTP.

## 4. Dimensional Model Diagram

### EER Diagram (MySQL Workbench)

We made this diagram with MySQL Workbench (Database > Reverse Engineer) from the `sakila_dw` database. It shows the 3 fact tables, the 5 dimension tables, the primary keys, the foreign keys and the relationships.

![EER Diagram](diagram/eerd_sakila_dw.png)

### Star schema

The same model drawn as a star schema. The fact tables are in orange and the dimensions are in blue.

![Star schema](diagram/star_schema.png)

## 5. ETL Design

The ETL is in `notebooks/2_etl.ipynb`. It is done with Python, pandas and SQLAlchemy.

### 5.1 Extract

We connect to the sakila database with `create_engine` and read the tables with `pd.read_sql`. We only take the columns that we need.

| Source table | Why we need it |
|---|---|
| rental | source of fact_rental and fact_customer_activity |
| payment | source of fact_payment and fact_customer_activity |
| inventory | to know the film and the store of each rental |
| customer | dim_customer |
| address, city, country | location of customers (question 3) and stores |
| film | dim_film |
| category, film_category | film category |
| language | film language |
| store | dim_store |
| staff | dim_staff and store manager name |

Not used: `actor`, `film_actor` and `film_text` (not needed for our 3 questions), and some columns like `last_update`, `picture`, `password`, `location`.

### 5.2 Transform

- **Joining tables:** address + city + country become one location table. film + film_category + category + language become dim_film. store + location + staff (manager) become dim_store.
- **Full names:** first_name + last_name, and changed from UPPER case to normal case (MARY SMITH to Mary Smith).
- **Cleaning:** remove extra spaces, emails to lower case, active 1/0 to Yes/No, remove duplicate rows with `drop_duplicates`.
- **Surrogate keys:** each dimension gets a new key 1, 2, 3 ... and the facts get these keys by merging on the original id.
- **Date keys:** dates are changed to an integer key like 20050524. dim_date has one row for every day from 2005-05-01 to 2006-02-28 (304 days).
- **Measures:** rental_count = 1, rental_days = return_date - rental_date (in days), amount from payment.
- **Missing return dates:** 183 rentals are not returned yet. For them return_date_key and rental_days are NULL and is_returned = 0.
- **Late returns:** if rental_days is more than the allowed rental_duration of the film then is_late = 1.
- **Film and store for payments:** a payment does not have a film, so we take the film and store from its rental.
- **Aggregation for fact 3:** we group the rentals and the payments by customer and month (`groupby`), then join them. The month is saved as its first day (20050701) so it can join with dim_date.
- **Historical changes:** right now we overwrite the dimension (SCD Type 1). If later we need history (for example a customer moves to another city) we can add start_date, end_date and is_current columns (SCD Type 2).

### 5.3 Load

- The empty tables are created first with `sql/01_create_dw.sql` (with primary keys and foreign keys).
- Old data is deleted first (facts before dimensions) so the notebook can be run again without duplicates.
- **Dimensions are loaded before facts**, because the fact tables have foreign keys to the dimensions. If we load a fact first, its keys point to rows that do not exist yet.
- Load order: dim_date, dim_customer, dim_film, dim_store, dim_staff, fact_rental, fact_payment, fact_customer_activity.
- Loading is done with `df.to_sql(..., if_exists="append", index=False)`.
- **New records:** in this project we do a full reload. For a daily load we would only take rows with a date (or last_update) after the last load and append them.
- **Changed records:** in a dimension, find the row by its original id and update it (Type 1), or close the old row and add a new one (Type 2).
- **Data quality:** before loading we check that no key is missing in the facts. After loading we run the checks in `3_data_quality.ipynb`.

### Data in the DW (after load)

| Table | Rows |
|---|---|
| dim_date | 304 |
| dim_customer | 599 |
| dim_film | 1,000 |
| dim_store | 2 |
| dim_staff | 2 |
| fact_rental | 16,044 |
| fact_payment | 16,044 |
| fact_customer_activity | 2,466 |

## 6. Data Quality Considerations

The rules are in `notebooks/3_data_quality.ipynb`. All 21 checks passed.

| # | Rule | Type |
|---|---|---|
| 1 | number of rentals, payments, customers and films in the DW = number in the source | completeness |
| 2 | total revenue in the DW = total revenue in the source (67,406.56) | accuracy |
| 3 | totals in fact_customer_activity (rentals, payments, revenue) = totals in the other facts | consistency |
| 4 | no NULL keys in the fact tables | completeness |
| 5 | every key in the facts exists in its dimension (no orphans) | referential integrity |
| 6 | no duplicate customers, films or dates | uniqueness |
| 7 | no negative payment amount | validity |
| 8 | return date is not before the rental date | validity |
| 9 | not returned rentals have no return date | consistency |
| 10 | every customer has a name and every film has a category | completeness |

Things we found but they are not errors:
- 24 payments have amount = 0 (maybe free rentals or promotions), we kept them.
- 183 films are not returned yet.

## 7. Conclusion

We changed the normalized sakila OLTP database into a star schema data warehouse with 3 fact tables, one for each business question, and 5 shared dimensions (date, customer, film, store, staff). The ETL in Python extracts the data, cleans it, creates surrogate and date keys, calculates the measures and the monthly customer summary, and loads the dimensions before the facts. The data quality checks show that all rows and the full revenue are in the warehouse.

Answers from `4_charts.ipynb`:

**Question 1 - Which films are rented most?**
Bucket Brotherhood is the most rented film (34 rentals), then Rocketeer Mother (33). By category, Sports (1,179) and Animation (1,166) have the most rentals and Music has the least.

**Question 2 - How does revenue change over time?**
Total revenue is $67,406.56. July 2005 is the best month ($28,368.91), then August ($24,070.14). By quarter, 2005 Q3 has $52,439.05 which is most of the revenue. The data has no rentals between September 2005 and January 2006 and only a few in February 2006 ($514.18), so the line goes down at the end.

**Question 3 - Which locations have the most customer activity?**
India has the most activity (60 customers, 1,572 rentals, $6,628.28), then China (1,426 rentals) and the United States (968 rentals). The most active city is Aurora, United States (50 rentals).

With this warehouse the managers can answer these questions with simple queries and decide which films to buy, plan for the busy months, and know where to focus their marketing.

### Charts

| | |
|---|---|
| ![](charts/q1_top_rented_films.png) | ![](charts/q1_rentals_by_category.png) |
| ![](charts/q2_monthly_revenue.png) | ![](charts/q2_quarterly_revenue.png) |
| ![](charts/q3_top_countries.png) | ![](charts/q3_top_cities.png) |
