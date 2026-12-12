-- =====================================================================
-- Case Study 2: Last Mile Delivery Cost
-- PostgreSQL (Neon), schema case2_logistic
-- H2_2024 (184 days) vs H1_2025 (181 days)
-- =====================================================================


-- ---------------------------------------------------------------------
-- Part 1. Checks
-- ---------------------------------------------------------------------

-- Q0. half_year values
-- Expected: H1_2025, H2_2024
select distinct half_year
from case2_logistic.fact_delivery_cost
order by half_year;


-- Q1. Cost reconciliation
-- Expected: total 500,000,000,000 (H2_2024) and 650,000,000,000 (H1_2025); difference 0
select
    c.half_year,
    sum(c.total_delivery_cost) as total_cost,
    sum(c.labor_cost)
      + sum(c.transportation_cost)
      + sum(c.hub_handling_cost)
      + sum(c.failed_redelivery_cost)
      + sum(c.outsourcing_cost) as sum_of_components,
    sum(c.total_delivery_cost)
      - (sum(c.labor_cost)
         + sum(c.transportation_cost)
         + sum(c.hub_handling_cost)
         + sum(c.failed_redelivery_cost)
         + sum(c.outsourcing_cost)) as difference
from case2_logistic.fact_delivery_cost as c
group by c.half_year
order by c.half_year desc;


-- Q2. Total shipments
-- Expected: 5,000,000 (H2_2024) and 5,400,000 (H1_2025)
select
    p.half_year,
    sum(p.shipment_volume) as total_shipments
from case2_logistic.fact_delivery_performance as p
group by p.half_year
order by p.half_year desc;


-- ---------------------------------------------------------------------
-- Part 2. Cost
-- ---------------------------------------------------------------------

-- Q3. Cost increase by component
-- Expected (increase, pct_change, contribution_share_pct):
--   outsourcing_cost        76,000,000,000   95.0   50.7
--   labor_cost              25,070,312,660   16.1   16.7
--   transportation_cost     24,410,567,590   16.1   16.3
--   hub_handling_cost       16,493,626,750   16.1   11.0
--   failed_redelivery_cost   8,025,493,000   74.4    5.4
with cost_by_component as (
    select half_year, 'labor_cost' as cost_component, sum(labor_cost) as cost
    from case2_logistic.fact_delivery_cost
    group by half_year
    union all
    select half_year, 'transportation_cost', sum(transportation_cost)
    from case2_logistic.fact_delivery_cost
    group by half_year
    union all
    select half_year, 'hub_handling_cost', sum(hub_handling_cost)
    from case2_logistic.fact_delivery_cost
    group by half_year
    union all
    select half_year, 'failed_redelivery_cost', sum(failed_redelivery_cost)
    from case2_logistic.fact_delivery_cost
    group by half_year
    union all
    select half_year, 'outsourcing_cost', sum(outsourcing_cost)
    from case2_logistic.fact_delivery_cost
    group by half_year
),
by_period as (
    select
        cost_component,
        sum(case when half_year = 'H2_2024' then cost else 0 end) as h2_2024,
        sum(case when half_year = 'H1_2025' then cost else 0 end) as h1_2025
    from cost_by_component
    group by cost_component
)
select
    cost_component,
    h2_2024,
    h1_2025,
    h1_2025 - h2_2024 as increase,
    round(100.0 * (h1_2025 - h2_2024) / h2_2024, 1) as pct_change,
    round(100.0 * (h1_2025 - h2_2024) / sum(h1_2025 - h2_2024) over (), 1) as contribution_share_pct
from by_period
order by increase desc;


-- Q4. Outsourced vs internal
-- Expected:
--   outsourced_shipments 522,400 to 952,800; outsourced_share_pct 10.4 to 17.6
--   cost_per_outsourced_shipment 153,139 to 163,728 (+6.9%)
--   internal_shipments 4,477,600 to 4,447,200
--   internal_cost_per_internal_shipment 91,392 to 106,852
with cost as (
    select
        half_year,
        sum(outsourcing_cost) as outsourcing_cost,
        sum(labor_cost) + sum(transportation_cost) + sum(hub_handling_cost) as internal_cost
    from case2_logistic.fact_delivery_cost
    group by half_year
),
volume as (
    select
        half_year,
        sum(shipment_volume) as shipment_volume,
        sum(outsourced_shipments) as outsourced_shipments,
        sum(internal_shipments) as internal_shipments
    from case2_logistic.fact_delivery_performance
    group by half_year
)
select
    v.half_year,
    v.shipment_volume,
    v.shipment_volume - v.outsourced_shipments - v.internal_shipments as volume_check,
    v.outsourced_shipments,
    round(100.0 * v.outsourced_shipments / v.shipment_volume, 1) as outsourced_share_pct,
    c.outsourcing_cost,
    round(c.outsourcing_cost::numeric / nullif(v.outsourced_shipments, 0), 0) as cost_per_outsourced_shipment,
    v.internal_shipments,
    c.internal_cost,
    round(c.internal_cost::numeric / nullif(v.internal_shipments, 0), 0) as internal_cost_per_internal_shipment
from volume as v
join cost as c on c.half_year = v.half_year
order by v.half_year desc;


-- ---------------------------------------------------------------------
-- Part 3. Capacity
-- ---------------------------------------------------------------------

-- Q5. Capacity and productivity
-- Expected (H2_2024 to H1_2025):
--   days 184 to 181; internal_shipments_per_day 24,335 to 24,570
--   hub_capacity_per_day 25,551 to 25,036; capacity_utilisation_pct 95.2 to 98.1
--   avg_riders_per_day 387 to 419; working_hours_per_day 3,097 to 3,355
--   overtime_pct_of_working_hours 7.5 to 13.7
--   internal_shipments_per_working_hour 7.86 to 7.32
--   avg_backlog_per_hub_day 128 to 208; avg_misroute_rate 0.0099 to 0.0124
select
    r.half_year,
    count(distinct r.date) as days,
    sum(r.internal_shipments) as internal_shipments,
    round(sum(r.internal_shipments)::numeric / count(distinct r.date), 0) as internal_shipments_per_day,
    sum(r.hub_capacity) as hub_capacity,
    round(sum(r.hub_capacity)::numeric / count(distinct r.date), 0) as hub_capacity_per_day,
    round(100.0 * sum(r.internal_shipments) / sum(r.hub_capacity), 1) as capacity_utilisation_pct,
    round(avg(r.capacity_utilization)::numeric, 3) as avg_capacity_utilization_column,
    round(sum(r.rider_count)::numeric / count(distinct r.date), 0) as avg_riders_per_day,
    round(sum(r.hub_staff_count)::numeric / count(distinct r.date), 0) as avg_hub_staff_per_day,
    sum(r.working_hours) as working_hours,
    round(sum(r.working_hours)::numeric / count(distinct r.date), 0) as working_hours_per_day,
    sum(r.overtime_hours) as overtime_hours,
    round(sum(r.overtime_hours)::numeric / count(distinct r.date), 1) as overtime_hours_per_day,
    round(100.0 * sum(r.overtime_hours)::numeric / sum(r.working_hours)::numeric, 1) as overtime_pct_of_working_hours,
    round(sum(r.internal_shipments)::numeric / sum(r.working_hours)::numeric, 2) as internal_shipments_per_working_hour,
    round(avg(r.backlog_parcels)::numeric, 0) as avg_backlog_per_hub_day,
    round(avg(r.misroute_rate)::numeric, 4) as avg_misroute_rate
from case2_logistic.fact_rider_hub_productivity as r
group by r.half_year
order by r.half_year desc;


-- ---------------------------------------------------------------------
-- Part 4. Hubs
-- ---------------------------------------------------------------------

-- Q6. Hubs in H1_2025
-- Expected: the three focus hubs (Long An, Hai Phong, Binh Duong) at 108.7% utilisation,
-- misroute 1.8%, outsourced share 28% to 31%; the other seven at 95.2%, 1.0% and 13%
with prod as (
    select
        hub_id,
        round(100.0 * sum(internal_shipments) / sum(hub_capacity), 1) as capacity_utilisation_pct,
        round(avg(backlog_parcels)::numeric, 0) as avg_backlog_per_hub_day,
        round(100 * avg(misroute_rate)::numeric, 1) as misroute_pct
    from case2_logistic.fact_rider_hub_productivity
    where half_year = 'H1_2025'
    group by hub_id
),
perf as (
    select
        hub_id,
        round(100.0 * sum(outsourced_shipments) / sum(shipment_volume), 0) as outsourced_share_pct
    from case2_logistic.fact_delivery_performance
    where half_year = 'H1_2025'
    group by hub_id
)
select
    h.hub_name,
    h.is_focus_hub,
    pr.capacity_utilisation_pct,
    pr.avg_backlog_per_hub_day,
    pr.misroute_pct,
    pe.outsourced_share_pct
from prod as pr
join perf as pe on pe.hub_id = pr.hub_id
join case2_logistic.dim_hub as h on h.hub_id = pr.hub_id
order by h.is_focus_hub desc, pr.capacity_utilisation_pct desc;


-- Q6b. Hubs in both periods
-- Expected: the focus hubs move from 95.2% to 108.7% utilisation; the other seven stay at 95.2%
with prod as (
    select
        hub_id,
        half_year,
        round(100.0 * sum(internal_shipments) / sum(hub_capacity), 1) as capacity_utilisation_pct,
        round(avg(backlog_parcels)::numeric, 0) as avg_backlog_per_hub_day,
        round(100 * avg(misroute_rate)::numeric, 1) as misroute_pct
    from case2_logistic.fact_rider_hub_productivity
    group by hub_id, half_year
),
perf as (
    select
        hub_id,
        half_year,
        round(100.0 * sum(outsourced_shipments) / sum(shipment_volume), 0) as outsourced_share_pct
    from case2_logistic.fact_delivery_performance
    group by hub_id, half_year
)
select
    h.hub_name,
    h.is_focus_hub,
    pr.half_year,
    pr.capacity_utilisation_pct,
    pr.avg_backlog_per_hub_day,
    pr.misroute_pct,
    pe.outsourced_share_pct
from prod as pr
join perf as pe on pe.hub_id = pr.hub_id and pe.half_year = pr.half_year
join case2_logistic.dim_hub as h on h.hub_id = pr.hub_id
order by h.is_focus_hub desc, h.hub_name, pr.half_year desc;


-- Q6c. Hub volume and capacity per day
-- Expected (examples): Binh Duong shipments 2,826 to 3,315 while capacity 2,611 to 2,135;
-- Ha Noi Central shipments 4,076 to 4,420 while capacity 3,852 to 4,038
with perf as (
    select
        hub_id,
        half_year,
        round(sum(shipment_volume)::numeric / count(distinct date), 0) as shipments_per_day,
        round(sum(internal_shipments)::numeric / count(distinct date), 0) as internal_shipments_per_day
    from case2_logistic.fact_delivery_performance
    group by hub_id, half_year
),
prod as (
    select
        hub_id,
        half_year,
        round(sum(hub_capacity)::numeric / count(distinct date), 0) as hub_capacity_per_day
    from case2_logistic.fact_rider_hub_productivity
    group by hub_id, half_year
)
select
    h.hub_name,
    h.is_focus_hub,
    pe.half_year,
    pe.shipments_per_day,
    pe.internal_shipments_per_day,
    pr.hub_capacity_per_day
from perf as pe
join prod as pr on pr.hub_id = pe.hub_id and pr.half_year = pe.half_year
join case2_logistic.dim_hub as h on h.hub_id = pe.hub_id
order by h.is_focus_hub desc, h.hub_name, pe.half_year desc;


-- Q6d. Focus vs other hubs
-- Expected:
--   focus hubs: internal 6,237 to 5,872; capacity 6,549 to 5,403 (-17.5%);
--               outsourced 828 to 2,470; shipments +18.1%
--   other hubs: shipments 20,109 to 21,492 (+6.9%); internal 18,098 to 18,698;
--               capacity 19,003 to 19,633 (+3.3%); outsourced 2,011 to 2,794
with perf as (
    select
        h.is_focus_hub,
        p.half_year,
        sum(p.shipment_volume)::numeric / count(distinct p.date) as shipments_per_day,
        sum(p.internal_shipments)::numeric / count(distinct p.date) as internal_shipments_per_day,
        sum(p.outsourced_shipments)::numeric / count(distinct p.date) as outsourced_shipments_per_day
    from case2_logistic.fact_delivery_performance as p
    join case2_logistic.dim_hub as h on h.hub_id = p.hub_id
    group by h.is_focus_hub, p.half_year
),
prod as (
    select
        h.is_focus_hub,
        r.half_year,
        sum(r.hub_capacity)::numeric / count(distinct r.date) as hub_capacity_per_day
    from case2_logistic.fact_rider_hub_productivity as r
    join case2_logistic.dim_hub as h on h.hub_id = r.hub_id
    group by h.is_focus_hub, r.half_year
)
select
    pe.is_focus_hub,
    pe.half_year,
    round(pe.shipments_per_day, 0) as shipments_per_day,
    round(pe.internal_shipments_per_day, 0) as internal_shipments_per_day,
    round(pr.hub_capacity_per_day, 0) as hub_capacity_per_day,
    round(pe.outsourced_shipments_per_day, 0) as outsourced_shipments_per_day,
    round(100 * (pe.shipments_per_day / lag(pe.shipments_per_day) over w - 1), 1) as shipments_change_pct,
    round(100 * (pr.hub_capacity_per_day / lag(pr.hub_capacity_per_day) over w - 1), 1) as capacity_change_pct,
    round(100 * (pe.outsourced_shipments_per_day / lag(pe.outsourced_shipments_per_day) over w - 1), 1) as outsourced_change_pct
from perf as pe
join prod as pr on pr.is_focus_hub = pe.is_focus_hub and pr.half_year = pe.half_year
window w as (partition by pe.is_focus_hub order by pe.half_year desc)
order by pe.is_focus_hub desc, pe.half_year desc;


-- ---------------------------------------------------------------------
-- Part 5. Service
-- ---------------------------------------------------------------------

-- Q7a. On time rate by hub group
-- On time rate = on time deliveries / successful deliveries
-- Expected: focus hubs 91.0 to 92.0; other hubs 93.8 to 94.8; delivery_check 0
select
    p.half_year,
    h.is_focus_hub,
    sum(p.successful_deliveries) as successful_deliveries,
    sum(p.on_time_deliveries) as on_time_deliveries,
    sum(p.late_deliveries) as late_deliveries,
    sum(p.successful_deliveries) - sum(p.on_time_deliveries) - sum(p.late_deliveries) as delivery_check,
    round(100.0 * sum(p.on_time_deliveries) / sum(p.successful_deliveries), 1) as on_time_rate_pct
from case2_logistic.fact_delivery_performance as p
join case2_logistic.dim_hub as h on h.hub_id = p.hub_id
group by p.half_year, h.is_focus_hub
order by p.half_year desc, h.is_focus_hub desc;


-- Q7b. Vendor performance
-- The vendor table has no successful deliveries column, so rates use outsourced shipments
-- Expected (H2_2024 to H1_2025):
--   Economy Courier       123,078 to 193,666; on time 91.7 to 91.3; failure 10.7 to 11.7; cost 128,245 to 139,337
--   FastShip Express      238,382 to 342,228; share 45.6 to 35.9; on time 95.5 to 95.5; cost 171,753 to 187,789
--   LocalPartner Network  160,940 to 416,906; share 30.8 to 43.8; on time 91.8 to 89.5; failure 10.4 to 14.2
select
    d.vendor_name,
    d.vendor_tier,
    v.half_year,
    sum(v.outsourced_shipments) as outsourced_shipments,
    round(100.0 * sum(v.outsourced_shipments)
          / sum(sum(v.outsourced_shipments)) over (partition by v.half_year), 1) as share_of_outsourced_pct,
    round(100.0 * sum(v.vendor_on_time_deliveries) / sum(v.outsourced_shipments), 1) as vendor_on_time_rate_pct,
    round(100.0 * sum(v.vendor_first_attempt_failed_shipments) / sum(v.outsourced_shipments), 1) as vendor_first_attempt_failed_pct,
    round(sum(v.vendor_cost)::numeric / sum(v.outsourced_shipments), 0) as cost_per_outsourced_shipment
from case2_logistic.fact_vendor_performance as v
join case2_logistic.dim_vendor as d on d.vendor_id = v.vendor_id
group by d.vendor_name, d.vendor_tier, v.half_year
order by d.vendor_name, v.half_year desc;


-- Q7c. Network on time rate
-- Expected: 93.1 (H2_2024) and 94.0 (H1_2025)
select
    p.half_year,
    round(100.0 * sum(p.on_time_deliveries) / sum(p.successful_deliveries), 1) as on_time_rate_pct
from case2_logistic.fact_delivery_performance as p
group by p.half_year
order by p.half_year desc;


-- ---------------------------------------------------------------------
-- Part 6. Version 2
-- ---------------------------------------------------------------------

-- Q9a. Parcel mix values
-- Expected: COD 5,720,104 and Prepaid 4,679,896; Urban 6,608,872 and Interprovincial 3,791,128;
-- Small 8,320,036 and Bulky 2,079,964 (each column sums to 10,400,000)
select 'payment_type' as column_name, payment_type as column_value, sum(shipment_volume) as shipments
from case2_logistic.fact_delivery_performance
group by payment_type
union all
select 'route_type', route_type, sum(shipment_volume)
from case2_logistic.fact_delivery_performance
group by route_type
union all
select 'size_type', size_type, sum(shipment_volume)
from case2_logistic.fact_delivery_performance
group by size_type
order by column_name, shipments desc;


-- Q9b. Harder parcel share
-- Conditional sums keep the denominator as all shipments
-- Expected: bulky 20 and COD 55 everywhere; interprovincial 35 to 45 at the focus hubs, 35 at the other hubs
select
    h.is_focus_hub,
    p.half_year,
    sum(p.shipment_volume) as shipments,
    round(100.0 * sum(case when p.size_type = 'Bulky' then p.shipment_volume else 0 end)
          / sum(p.shipment_volume), 1) as bulky_share_pct,
    round(100.0 * sum(case when p.payment_type = 'COD' then p.shipment_volume else 0 end)
          / sum(p.shipment_volume), 1) as cod_share_pct,
    round(100.0 * sum(case when p.route_type = 'Inter-province' then p.shipment_volume else 0 end)
          / sum(p.shipment_volume), 1) as inter_province_share_pct
from case2_logistic.fact_delivery_performance as p
join case2_logistic.dim_hub as h on h.hub_id = p.hub_id
group by h.is_focus_hub, p.half_year
order by h.is_focus_hub desc, p.half_year desc;


-- Q9c. Interprovincial vs urban
-- Delivery days and SLA days are weighted by shipment volume
-- Expected (focus hubs, H2_2024 to H1_2025):
--   interprovincial: outsourced 16.0 to 38.3; delivery days 2.65 to 3.05; on time 81.7 to 83.9
--   urban:           outsourced  9.4 to 22.5; delivery days 1.95 to 2.35; on time 96.0 to 98.6
-- Other hubs, urban: delivery days 1.95 in both periods
select
    h.is_focus_hub,
    p.half_year,
    p.route_type,
    sum(p.shipment_volume) as shipments,
    round(100.0 * sum(p.outsourced_shipments) / sum(p.shipment_volume), 1) as outsourced_share_pct,
    round(sum(p.avg_delivery_days * p.shipment_volume)::numeric / sum(p.shipment_volume), 2) as avg_delivery_days,
    round(sum(p.sla_target_days * p.shipment_volume)::numeric / sum(p.shipment_volume), 2) as avg_sla_target_days,
    round(100.0 * sum(p.first_attempt_failed_shipments) / sum(p.shipment_volume), 1) as first_attempt_failed_pct,
    round(100.0 * sum(p.on_time_deliveries) / sum(p.successful_deliveries), 1) as on_time_rate_pct
from case2_logistic.fact_delivery_performance as p
join case2_logistic.dim_hub as h on h.hub_id = p.hub_id
group by h.is_focus_hub, p.half_year, p.route_type
order by h.is_focus_hub desc, p.half_year desc, p.route_type;


-- Q10. Failed deliveries
-- Expected: focus hubs first attempt failure 8.0 to 14.0, redelivery 6.0 to 10.5;
-- other hubs 7.4 to 9.6; redelivery of failed parcels about 75% in every group
select
    h.is_focus_hub,
    p.half_year,
    sum(p.shipment_volume) as shipments,
    round(100.0 * sum(p.first_attempt_failed_shipments) / sum(p.shipment_volume), 1) as first_attempt_failed_pct,
    round(100.0 * sum(p.redelivery_shipments) / sum(p.shipment_volume), 1) as redelivery_pct,
    round(100.0 * sum(p.return_to_sender_shipments) / sum(p.shipment_volume), 1) as return_to_sender_pct,
    round(100.0 * sum(p.redelivery_shipments) / sum(p.first_attempt_failed_shipments), 1) as redelivery_of_failed_pct
from case2_logistic.fact_delivery_performance as p
join case2_logistic.dim_hub as h on h.hub_id = p.hub_id
group by h.is_focus_hub, p.half_year
order by h.is_focus_hub desc, p.half_year desc;


-- Q10b. Backlog
-- Expected: focus hubs 109 to 366 parcels per hub per day, 5.0% to 20.3% of capacity;
-- other hubs 135 to 140, 5.0% in both periods
select
    h.is_focus_hub,
    r.half_year,
    count(*) as hub_days,
    round(avg(r.backlog_parcels)::numeric, 0) as avg_backlog_per_hub_day,
    round(100.0 * sum(r.backlog_parcels) / sum(r.hub_capacity), 1) as backlog_pct_of_capacity
from case2_logistic.fact_rider_hub_productivity as r
join case2_logistic.dim_hub as h on h.hub_id = r.hub_id
group by h.is_focus_hub, r.half_year
order by h.is_focus_hub desc, r.half_year desc;


-- Q11. Productivity by hub group
-- internal_per_working_hour is the productivity measure: successful_deliveries in this
-- table also includes parcels delivered by vendors, so it is kept for reference only
-- Expected: focus hubs internal per working hour 7.40 to 5.93, riders 35 to 41,
-- overtime 7.5% to 22.5%; other hubs 8.03 to 7.91, riders 40 to 42, overtime 7.5% to 10.0%
select
    h.is_focus_hub,
    r.half_year,
    count(*) as hub_days,
    round(sum(r.successful_deliveries)::numeric / sum(r.working_hours)::numeric, 2) as successful_per_working_hour,
    round(sum(r.internal_shipments)::numeric / sum(r.working_hours)::numeric, 2) as internal_per_working_hour,
    round(sum(r.successful_deliveries)::numeric / sum(r.rider_count), 1) as successful_per_rider_day,
    round(avg(r.rider_count)::numeric, 0) as riders_per_hub_day,
    round(100.0 * sum(r.overtime_hours)::numeric / sum(r.working_hours)::numeric, 1) as overtime_pct
from case2_logistic.fact_rider_hub_productivity as r
join case2_logistic.dim_hub as h on h.hub_id = r.hub_id
group by h.is_focus_hub, r.half_year
order by h.is_focus_hub desc, r.half_year desc;


-- Q11b. Monthly timeline
-- Assumes the date column is stored as text in YYYY-MM-DD format
-- Expected: at the focus hubs every measure changes in January 2025 (capacity per day
-- 7,420 in December to 5,761 in January; interprovincial share 35 to 45; first attempt
-- failure 8 to 14; internal per working hour 7.41 to 5.93; backlog 5.0% to 20.3%;
-- outsourced share 11.7% to 29.6%)
with prod as (
    select
        h.is_focus_hub,
        left(r.date, 7) as year_month,
        round(sum(r.hub_capacity)::numeric / count(distinct r.date), 0) as capacity_per_day,
        round(sum(r.internal_shipments)::numeric / sum(r.working_hours)::numeric, 2) as internal_per_working_hour,
        round(100.0 * sum(r.backlog_parcels) / sum(r.hub_capacity), 1) as backlog_pct_of_capacity
    from case2_logistic.fact_rider_hub_productivity as r
    join case2_logistic.dim_hub as h on h.hub_id = r.hub_id
    group by h.is_focus_hub, left(r.date, 7)
),
perf as (
    select
        h.is_focus_hub,
        left(p.date, 7) as year_month,
        round(100.0 * sum(case when p.route_type = 'Inter-province' then p.shipment_volume else 0 end)
              / sum(p.shipment_volume), 1) as inter_province_share_pct,
        round(100.0 * sum(p.first_attempt_failed_shipments) / sum(p.shipment_volume), 1) as first_attempt_failed_pct,
        round(100.0 * sum(p.outsourced_shipments) / sum(p.shipment_volume), 1) as outsourced_share_pct
    from case2_logistic.fact_delivery_performance as p
    join case2_logistic.dim_hub as h on h.hub_id = p.hub_id
    group by h.is_focus_hub, left(p.date, 7)
)
select
    pr.is_focus_hub,
    pr.year_month,
    pr.capacity_per_day,
    pe.inter_province_share_pct,
    pe.first_attempt_failed_pct,
    pr.internal_per_working_hour,
    pr.backlog_pct_of_capacity,
    pe.outsourced_share_pct
from prod as pr
join perf as pe on pe.is_focus_hub = pr.is_focus_hub and pe.year_month = pr.year_month
order by pr.is_focus_hub desc, pr.year_month;
