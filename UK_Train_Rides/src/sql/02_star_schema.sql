use UKTrainRides;
go

drop table if exists fact_rides;
drop table if exists dim_date;
drop table if exists dim_station;
drop table if exists dim_ticket;
drop table if exists dim_purchase;
drop table if exists dim_status;
go

-- Store unique stations from departure and arrival locations
create table dim_station (
    station_key  integer identity(1,1) primary key,
    station_name varchar(60) not null unique
);
insert into dim_station (station_name)
select departure_station from stg_clean
union
select arrival_station from stg_clean;

-- Store unique combinations of ticket classes and types
create table dim_ticket (
    ticket_key   integer identity(1,1) primary key,
    ticket_class varchar(20) not null,
    ticket_type  varchar(20) not null,
    unique (ticket_class, ticket_type)
);
insert into dim_ticket (ticket_class, ticket_type)
select distinct ticket_class, ticket_type from stg_clean;

-- Store unique combinations of purchase types, payment methods, and railcards
create table dim_purchase (
    purchase_key   integer identity(1,1) primary key,
    purchase_type  varchar(20) not null,
    payment_method varchar(20) not null,
    railcard       varchar(20) not null,
    unique (purchase_type, payment_method, railcard)
);
insert into dim_purchase (purchase_type, payment_method, railcard)
select distinct purchase_type, payment_method, railcard from stg_clean;

-- Store unique combinations of journey statuses and associated delay reasons
create table dim_status (
    status_key     integer identity(1,1) primary key,
    journey_status varchar(20) not null,
    delay_reason   varchar(60) not null,
    unique (journey_status, delay_reason)
);
insert into dim_status (journey_status, delay_reason)
select distinct journey_status,
       isnull(nullif(delay_reason, ''), 'not applicable')
from stg_clean;

-- Store a continuous calendar dimension spanning from the earliest purchase date to the latest journey date
create table dim_date (
    date_key    integer primary key,          
    full_date   date not null,
    day_of_week varchar(9) not null,
    [month]     integer not null,
    [year]      integer not null,
    is_weekend  bit not null     
);
declare @start date = (select min(cast(purchase_date as date)) from stg_clean);
declare @end   date = (select max(cast(journey_date  as date)) from stg_clean);
with days as (
    select @start as dt
    union all
    select dateadd(day, 1, dt) from days where dt < @end
)
insert into dim_date (date_key, full_date, day_of_week, [month], [year], is_weekend)
select year(dt) * 10000 + month(dt) * 100 + day(dt),
       dt,
       datename(weekday, dt),
       month(dt),
       year(dt),
       case when datename(weekday, dt) in ('saturday', 'sunday') then 1 else 0 end
from days
option (maxrecursion 0);

-- Store transaction-level fact records linking dimensions with ride metrics and details
create table fact_rides (
    transaction_id        varchar(30)  not null primary key,
    purchase_date_key     integer not null references dim_date(date_key),
    journey_date_key      integer not null references dim_date(date_key),
    departure_station_key integer not null references dim_station(station_key),
    arrival_station_key   integer not null references dim_station(station_key),
    ticket_key            integer not null references dim_ticket(ticket_key),
    purchase_key          integer not null references dim_purchase(purchase_key),
    status_key            integer not null references dim_status(status_key),
    purchase_time         time(0) not null,
    departure_time        time(0) not null,
    arrival_time          time(0) not null,
    actual_arrival_time   time(0) null,   
    price                 decimal(8,2) not null check (price > 0),
    delay_minutes         integer null,       
    refund_requested      bit not null
);

insert into fact_rides
select s.transaction_id,
       cast(replace(s.purchase_date, '-', '') as integer),
       cast(replace(s.journey_date,  '-', '') as integer),
       dep.station_key,
       arr.station_key,
       t.ticket_key,
       p.purchase_key,
       st.status_key,
       cast(s.purchase_time as time(0)),
       cast(s.departure_time as time(0)),
       cast(s.arrival_time as time(0)),
       cast(nullif(s.actual_arrival_time, '') as time(0)),
       cast(s.price as decimal(8,2)),
       cast(nullif(s.delay_minutes, '') as integer),
       cast(s.refund_requested as bit)
from stg_clean s
join dim_station  dep on dep.station_name = s.departure_station
join dim_station  arr on arr.station_name = s.arrival_station
join dim_ticket   t   on t.ticket_class = s.ticket_class and t.ticket_type = s.ticket_type
join dim_purchase p   on p.purchase_type = s.purchase_type and p.payment_method = s.payment_method
                     and p.railcard = s.railcard
join dim_status   st  on st.journey_status = s.journey_status
                     and st.delay_reason = isnull(nullif(s.delay_reason, ''), 'not applicable');
go

-- check row counts across all dimension and fact tables
select (select count(*) from dim_station)  as stations,   -- Expected: 31
       (select count(*) from dim_ticket)   as tickets,    -- Expected: 6
       (select count(*) from dim_purchase) as purchases,  -- Expected: 23
       (select count(*) from dim_status)   as statuses,   -- Expected: 11
       (select count(*) from dim_date)     as dates,      -- Expected: 145
       (select count(*) from fact_rides)   as fact_rows;  -- Expected: 31653
go