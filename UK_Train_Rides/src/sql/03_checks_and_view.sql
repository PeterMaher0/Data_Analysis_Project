Use UKTrainRides;
go

-- Data checks
with db as (
    select 'rows' as metric, cast(count(*) as varchar(50)) as value from fact_rides
    union all select 'total_price', cast(cast(sum(price) as integer) as varchar(50)) from fact_rides
    union all select 'price_of_refund_requests', cast(cast(sum(price) as integer) as varchar(50))
              from fact_rides where refund_requested = 1
    union all select 'refund_requests', cast(sum(cast(refund_requested as integer)) as varchar(50)) from fact_rides
    union all select 'on_time', cast(count(*) as varchar(50)) from fact_rides f
              join dim_status s on s.status_key = f.status_key where s.journey_status = 'on time'
    union all select 'delayed', cast(count(*) as varchar(50)) from fact_rides f
              join dim_status s on s.status_key = f.status_key where s.journey_status = 'delayed'
    union all select 'cancelled', cast(count(*) as varchar(50)) from fact_rides f
              join dim_status s on s.status_key = f.status_key where s.journey_status = 'cancelled'
    union all select 'distinct_stations', cast(count(*) as varchar(50)) from dim_station
    union all select 'first_journey_date', convert(varchar(10), min(d.full_date), 23)
              from fact_rides f join dim_date d on d.date_key = f.journey_date_key
    union all select 'last_journey_date', convert(varchar(10), max(d.full_date), 23)
              from fact_rides f join dim_date d on d.date_key = f.journey_date_key
)
select c.metric, c.value as expected_from_python, db.value as in_database,
       case when c.value = db.value then 'ok' else 'mismatch' end as result
from control_totals c
left join db on db.metric = c.metric;

select (select count(*) from raw_rides) as raw_rows,
       (select count(*) from fact_rides) as fact_rows;
go

-- create a flat table for extracting data
drop view if exists vw_rides_flat;
go
create view vw_rides_flat as
select f.transaction_id,
       pd.full_date as purchase_date,
       f.purchase_time,
       jd.full_date as journey_date,
       f.departure_time,
       f.arrival_time,
       f.actual_arrival_time,
       p.purchase_type,
       p.payment_method,
       p.railcard,
       t.ticket_class,
       t.ticket_type,
       f.price,
       dep.station_name as departure_station,
       arr.station_name as arrival_station,
       dep.station_name + ' to ' + arr.station_name as route,
       st.journey_status,
       st.delay_reason,
       f.delay_minutes,
       f.refund_requested
from fact_rides f
join dim_date     pd  on pd.date_key = f.purchase_date_key
join dim_date     jd  on jd.date_key = f.journey_date_key
join dim_station  dep on dep.station_key = f.departure_station_key
join dim_station  arr on arr.station_key = f.arrival_station_key
join dim_ticket   t   on t.ticket_key = f.ticket_key
join dim_purchase p   on p.purchase_key = f.purchase_key
join dim_status   st  on st.status_key = f.status_key;
go


select * from vw_rides_flat order by journey_date, departure_time;
go