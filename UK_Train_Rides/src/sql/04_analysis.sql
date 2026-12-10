use UKTrainRides;
go

-- ============================= revenue and demand ============================= 

-- q1. what is total revenue, and how does it change by month?
select sum(price) as total_revenue, count(*) as tickets
from vw_rides_flat;

select convert(char(7), journey_date, 23) as journey_month, count(*) as tickets, sum(price) as revenue
from vw_rides_flat
group by convert(char(7), journey_date, 23)
order by journey_month;

-- q2. how does revenue split by ticket class and ticket type?
select ticket_class, ticket_type, count(*) as tickets, sum(price) as revenue
from vw_rides_flat
group by ticket_class, ticket_type
order by ticket_class, ticket_type;

-- q3. how does average price vary by ticket class, type and railcard?
select ticket_class, ticket_type, railcard, count(*) as tickets, round(avg(price), 2) as avg_price
from vw_rides_flat
group by ticket_class, ticket_type, railcard
order by ticket_class, ticket_type, railcard;

-- q4. which routes earn the most revenue?
select top 10 route, sum(price) as revenue, count(*) as tickets
from vw_rides_flat
group by route
order by revenue desc;

-- q5. which routes are the most popular by tickets sold?
select top 10 route, count(*) as tickets, sum(price) as revenue
from vw_rides_flat
group by route
order by tickets desc;

-- q6. what are the peak travel hours?
select datepart(hour, departure_time) as departure_hour, count(*) as tickets
from vw_rides_flat
group by datepart(hour, departure_time)
order by departure_hour;

-- q7. which days of the week are busiest?
with daily as (
    select journey_date, count(*) as tickets
    from vw_rides_flat
    group by journey_date
)
select datediff(day, '19000101', journey_date) % 7 as weekday_number,   -- 0 = monday
       datename(weekday, journey_date) as weekday,
       count(*) as days,
       round(avg(tickets * 1.0), 1) as avg_tickets_per_day,
       round(avg(case when tickets >= 200 then tickets * 1.0 end), 1) as avg_excl_low_days
from daily
group by datediff(day, '19000101', journey_date) % 7, datename(weekday, journey_date)
order by weekday_number;

-- q8. how does daily demand change over time?
with daily as (
    select journey_date, count(*) as tickets, sum(price) as revenue
    from vw_rides_flat
    group by journey_date
)
select journey_date, tickets, revenue,
       round(avg(tickets * 1.0) over (order by journey_date rows between 6 preceding and current row), 2) as tickets_7day_avg
from daily
order by journey_date;

-- q9. how far ahead do passengers book, by ticket type?
with t as (
    select ticket_type, datediff(day, purchase_date, journey_date) as lead_days
    from vw_rides_flat
)
select ticket_type,
       case when lead_days = 0 then 1 when lead_days = 1 then 2 when lead_days <= 3 then 3
            when lead_days <= 7 then 4 when lead_days <= 14 then 5 else 6 end as bucket_order,
       case when lead_days = 0 then '0 (same day)' when lead_days = 1 then '1 day' when lead_days <= 3 then '2-3 days'
            when lead_days <= 7 then '4-7 days' when lead_days <= 14 then '8-14 days' else '15+ days' end as lead_time,
       count(*) as tickets
from t
group by ticket_type,
       case when lead_days = 0 then 1 when lead_days = 1 then 2 when lead_days <= 3 then 3
            when lead_days <= 7 then 4 when lead_days <= 14 then 5 else 6 end,
       case when lead_days = 0 then '0 (same day)' when lead_days = 1 then '1 day' when lead_days <= 3 then '2-3 days'
            when lead_days <= 7 then '4-7 days' when lead_days <= 14 then '8-14 days' else '15+ days' end
order by ticket_type, bucket_order;

-- q10. what share of tickets are bought online versus at the station, by ticket class and type?
select ticket_class, ticket_type, purchase_type, count(*) as tickets,
       round(100.0 * count(*) / sum(count(*)) over (partition by ticket_class, ticket_type), 1) as pct_of_group
from vw_rides_flat
group by ticket_class, ticket_type, purchase_type
order by ticket_class, ticket_type, purchase_type;

-- q11. which payment methods are used most?
select payment_method, count(*) as tickets, sum(price) as revenue,
       round(100.0 * count(*) / sum(count(*)) over (), 1) as pct_of_tickets
from vw_rides_flat
group by payment_method
order by tickets desc;

-- ===================== reliability and refunds =====================

-- q12. what share of journeys are on time, delayed or cancelled, overall and by month?
select journey_status, count(*) as tickets,
       round(100.0 * count(*) / sum(count(*)) over (), 1) as pct
from vw_rides_flat
group by journey_status
order by tickets desc;

select convert(char(7), journey_date, 23) as journey_month, journey_status, count(*) as tickets,
       round(100.0 * count(*) / sum(count(*)) over (partition by convert(char(7), journey_date, 23)), 1) as pct_of_month
from vw_rides_flat
group by convert(char(7), journey_date, 23), journey_status
order by journey_month, journey_status;

-- q13. which routes have the highest delay and cancellation rates?
select top 10 route, count(*) as tickets,
       sum(case when journey_status = 'delayed' then 1 else 0 end) as delayed,
       sum(case when journey_status = 'cancelled' then 1 else 0 end) as cancelled,
       round(100.0 * sum(case when journey_status <> 'on time' then 1 else 0 end) / count(*), 1) as disruption_pct
from vw_rides_flat
group by route
having count(*) >= 100
order by disruption_pct desc;

-- q14. when are disruptions most likely, by hour and weekday?
select datediff(day, '19000101', journey_date) % 7 as weekday_number,   -- 0 = monday
       datename(weekday, journey_date) as weekday,
       datepart(hour, departure_time) as departure_hour,
       count(*) as tickets,
       round(100.0 * sum(case when journey_status <> 'on time' then 1 else 0 end) / count(*), 1) as disruption_pct
from vw_rides_flat
group by datediff(day, '19000101', journey_date) % 7, datename(weekday, journey_date), datepart(hour, departure_time)
order by weekday_number, departure_hour;

-- q15. what are the main reasons for delays and cancellations?
select delay_reason, journey_status, count(*) as tickets
from vw_rides_flat
where journey_status <> 'on time'
group by delay_reason, journey_status
order by delay_reason, journey_status;

-- q16. how long are delays, and how does that vary by reason?
select case when delay_minutes = 0 then 1 when delay_minutes <= 15 then 2 when delay_minutes <= 30 then 3
            when delay_minutes <= 60 then 4 else 5 end as band_order,
       case when delay_minutes = 0 then '0 min' when delay_minutes <= 15 then '1-15 min' when delay_minutes <= 30 then '16-30 min'
            when delay_minutes <= 60 then '31-60 min' else 'over 60 min' end as delay_band,
       count(*) as tickets
from vw_rides_flat
where journey_status = 'delayed'
group by case when delay_minutes = 0 then 1 when delay_minutes <= 15 then 2 when delay_minutes <= 30 then 3
              when delay_minutes <= 60 then 4 else 5 end,
         case when delay_minutes = 0 then '0 min' when delay_minutes <= 15 then '1-15 min' when delay_minutes <= 30 then '16-30 min'
              when delay_minutes <= 60 then '31-60 min' else 'over 60 min' end
order by band_order;

select delay_reason, count(*) as delayed_tickets, round(avg(delay_minutes * 1.0), 1) as avg_delay_minutes,
       max(delay_minutes) as max_delay_minutes
from vw_rides_flat
where journey_status = 'delayed'
group by delay_reason
order by avg_delay_minutes desc;

-- q17. what share of delayed and cancelled journeys lead to a refund request?
select journey_status, count(*) as tickets,
       sum(cast(refund_requested as integer)) as refund_requests,
       round(100.0 * sum(cast(refund_requested as integer)) / count(*), 1) as refund_pct
from vw_rides_flat
group by journey_status
order by tickets desc;

-- q18. does delay length affect the chance of a refund request?
select case when journey_status = 'cancelled' then 6 when delay_minutes = 0 then 1 when delay_minutes <= 15 then 2
            when delay_minutes <= 30 then 3 when delay_minutes <= 60 then 4 else 5 end as band_order,
       case when journey_status = 'cancelled' then 'cancelled' when delay_minutes = 0 then '0 min' when delay_minutes <= 15 then '1-15 min'
            when delay_minutes <= 30 then '16-30 min' when delay_minutes <= 60 then '31-60 min' else 'over 60 min' end as band,
       count(*) as tickets,
       sum(cast(refund_requested as integer)) as refund_requests,
       round(100.0 * sum(cast(refund_requested as integer)) / count(*), 1) as refund_pct
from vw_rides_flat
where journey_status <> 'on time'
group by case when journey_status = 'cancelled' then 6 when delay_minutes = 0 then 1 when delay_minutes <= 15 then 2
              when delay_minutes <= 30 then 3 when delay_minutes <= 60 then 4 else 5 end,
         case when journey_status = 'cancelled' then 'cancelled' when delay_minutes = 0 then '0 min' when delay_minutes <= 15 then '1-15 min'
              when delay_minutes <= 30 then '16-30 min' when delay_minutes <= 60 then '31-60 min' else 'over 60 min' end
order by band_order;

-- q19. how much revenue is tied up in refund requests, by month and by route?
select sum(price) as refund_request_value, count(*) as refund_requests
from vw_rides_flat
where refund_requested = 1;

select convert(char(7), journey_date, 23) as journey_month, sum(price) as refund_request_value, count(*) as refund_requests
from vw_rides_flat
where refund_requested = 1
group by convert(char(7), journey_date, 23)
order by journey_month;

select top 10 route, sum(price) as refund_request_value, count(*) as refund_requests
from vw_rides_flat
where refund_requested = 1
group by route
order by refund_request_value desc;
go