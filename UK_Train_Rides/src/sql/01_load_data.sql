-- loading csv

if db_id('UKTrainRides') is null create database UKTrainRides;
go
use UKTrainRides;
go

-- Create the raw_rides table to store raw text data from railway.csv
drop table if exists raw_rides;
create table raw_rides (
    transaction_id      varchar(100), date_of_purchase varchar(100), time_of_purchase varchar(100),
    purchase_type       varchar(100), payment_method   varchar(100), railcard         varchar(100),
    ticket_class        varchar(100), ticket_type      varchar(100), price            varchar(100),
    departure_station   varchar(100), arrival_destination varchar(100), date_of_journey varchar(100),
    departure_time      varchar(100), arrival_time     varchar(100), actual_arrival_time varchar(100),
    journey_status      varchar(100), reason_for_delay varchar(100), refund_request   varchar(100)
);

-- Create the stg_clean table to store cleaned text data processed by Python
drop table if exists stg_clean;
create table stg_clean (
    transaction_id      varchar(100), purchase_date    varchar(100), purchase_time    varchar(100),
    purchase_type       varchar(100), payment_method   varchar(100), railcard         varchar(100),
    ticket_class        varchar(100), ticket_type      varchar(100), price            varchar(100),
    departure_station   varchar(100), arrival_station  varchar(100), journey_date     varchar(100),
    departure_time      varchar(100), arrival_time     varchar(100), actual_arrival_time varchar(100),
    journey_status      varchar(100), delay_reason     varchar(100), refund_requested varchar(100),
    delay_minutes       varchar(100)
);

-- Create the control_totals table to store verification metrics from python
drop table if exists control_totals;
create table control_totals (metric varchar(50), value varchar(50));

bulk insert raw_rides     from 'C:\Users\Peter\Downloads\UK Train Rides\data\raw\railway.csv'
with (format = 'csv', firstrow = 2, fieldterminator = ',', rowterminator = '0x0d0a');
bulk insert stg_clean     from 'C:\Users\Peter\Downloads\UK Train Rides\data\clean\rides_clean.csv'
with (format = 'csv', firstrow = 2, fieldterminator = ',', rowterminator = '0x0d0a');
bulk insert control_totals from 'C:\Users\Peter\Downloads\UK Train Rides\data\clean\control_totals.csv'
with (format = 'csv', firstrow = 2, fieldterminator = ',', rowterminator = '0x0d0a');

-- Count table rows to verify data loading results
select (select count(*) from raw_rides)       as raw_rows,       -- Expected: 31653
       (select count(*) from stg_clean)       as clean_rows,     -- Expected: 31653
       (select count(*) from control_totals)  as totals_rows;    -- Expected: 10
-- Query to validate data formatting and line endings in tables
select count(*) as raw_bad_line_endings   from raw_rides where refund_request not in ('yes', 'no');
select count(*) as clean_bad_line_endings from stg_clean where delay_minutes like '%[^0-9]%';
go