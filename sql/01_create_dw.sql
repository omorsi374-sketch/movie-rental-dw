-- Movie Rental Data Warehouse
-- this script creates the data warehouse database (sakila_dw)
-- run it one time in MySQL Workbench before running the ETL notebook

DROP DATABASE IF EXISTS sakila_dw;
CREATE DATABASE sakila_dw;
USE sakila_dw;

-- ======================
-- Dimension tables
-- ======================

CREATE TABLE dim_date (
    date_key      INT PRIMARY KEY,      -- like 20050524
    full_date     DATE NOT NULL,
    day_of_month  INT,
    month_number  INT,
    month_name    VARCHAR(10),
    quarter       INT,
    year          INT,
    day_name      VARCHAR(10),
    is_weekend    VARCHAR(3)
);

CREATE TABLE dim_customer (
    customer_key  INT PRIMARY KEY,
    customer_id   INT NOT NULL,         -- id from the OLTP system
    full_name     VARCHAR(100),
    email         VARCHAR(100),
    active        VARCHAR(3),
    district      VARCHAR(50),
    city          VARCHAR(50),
    country       VARCHAR(50),
    create_date   DATE
);

CREATE TABLE dim_film (
    film_key          INT PRIMARY KEY,
    film_id           INT NOT NULL,
    title             VARCHAR(150),
    category          VARCHAR(30),
    language          VARCHAR(20),
    rating            VARCHAR(10),
    release_year      INT,
    length_minutes    INT,
    rental_duration   INT,              -- allowed rental days
    rental_rate       DECIMAL(4,2),
    replacement_cost  DECIMAL(5,2)
);

CREATE TABLE dim_store (
    store_key     INT PRIMARY KEY,
    store_id      INT NOT NULL,
    address       VARCHAR(100),
    city          VARCHAR(50),
    country       VARCHAR(50),
    manager_name  VARCHAR(100)
);

CREATE TABLE dim_staff (
    staff_key     INT PRIMARY KEY,
    staff_id      INT NOT NULL,
    full_name     VARCHAR(100),
    email         VARCHAR(100),
    store_id      INT,
    active        VARCHAR(3)
);

-- ======================
-- Fact tables
-- ======================

-- Fact 1 (question 1: which films are rented most?)
-- grain: one row = one rental (one film copy rented by one customer)
CREATE TABLE fact_rental (
    rental_id         INT PRIMARY KEY,
    rental_date_key   INT NOT NULL,
    return_date_key   INT NULL,         -- NULL if the film is not returned yet
    customer_key      INT NOT NULL,
    film_key          INT NOT NULL,
    store_key         INT NOT NULL,
    staff_key         INT NOT NULL,
    rental_count      INT,              -- always 1, used for SUM
    rental_days       INT NULL,
    is_returned       INT,              -- 1 or 0
    is_late           INT,              -- 1 or 0
    FOREIGN KEY (rental_date_key) REFERENCES dim_date(date_key),
    FOREIGN KEY (return_date_key) REFERENCES dim_date(date_key),
    FOREIGN KEY (customer_key) REFERENCES dim_customer(customer_key),
    FOREIGN KEY (film_key) REFERENCES dim_film(film_key),
    FOREIGN KEY (store_key) REFERENCES dim_store(store_key),
    FOREIGN KEY (staff_key) REFERENCES dim_staff(staff_key)
);

-- Fact 2 (question 2: how does revenue change by month, quarter and year?)
-- grain: one row = one payment
CREATE TABLE fact_payment (
    payment_id        INT PRIMARY KEY,
    payment_date_key  INT NOT NULL,
    customer_key      INT NOT NULL,
    film_key          INT NOT NULL,
    store_key         INT NOT NULL,
    staff_key         INT NOT NULL,
    rental_id         INT,              -- degenerate dimension
    amount            DECIMAL(5,2),
    FOREIGN KEY (payment_date_key) REFERENCES dim_date(date_key),
    FOREIGN KEY (customer_key) REFERENCES dim_customer(customer_key),
    FOREIGN KEY (film_key) REFERENCES dim_film(film_key),
    FOREIGN KEY (store_key) REFERENCES dim_store(store_key),
    FOREIGN KEY (staff_key) REFERENCES dim_staff(staff_key)
);

-- Fact 3 (question 3: which cities and countries have the most customer activity?)
-- grain: one row = one customer in one month (monthly summary)
CREATE TABLE fact_customer_activity (
    customer_key      INT NOT NULL,
    month_date_key    INT NOT NULL,     -- first day of the month, like 20050701
    rentals           INT,
    payments          INT,
    revenue           DECIMAL(8,2),
    late_returns      INT,
    PRIMARY KEY (customer_key, month_date_key),
    FOREIGN KEY (customer_key) REFERENCES dim_customer(customer_key),
    FOREIGN KEY (month_date_key) REFERENCES dim_date(date_key)
);
