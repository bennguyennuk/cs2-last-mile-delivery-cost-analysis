# Last Mile Delivery Cost Analysis

This is a data analytics case study based on a training dataset.
It was completed between November 2026 and December 2026.
The analysis uses SQL on PostgreSQL, Power BI and DAX.

## Business question

Total delivery cost rose from VND 500bn in H2 2024 to VND 650bn in H1 2025.
This is an increase of VND 150bn, or 30.0%.
Over the same period, the on time rate moved only from 93.1% to 94.0%.
The case study asks why delivery cost rose by VND 150bn while the on time rate barely moved.

## Approach

- The data was reconciled before any analysis.
  The five cost components add up to total cost.
  Outsourced and internal shipments add up to total shipments.
  Successful deliveries equal on time deliveries plus late deliveries.
- The VND 150bn rise was split into a volume effect and a cost per shipment effect.
  This used sequential substitution, with volume changed first.
- The rise was also split into five cost components.
  These are outsourcing, labour, transport, hub handling and failed delivery.
- Total cost was grouped into three parts.
  These are successful delivery, failed delivery and redelivery, and outsourcing.
  In H1 2025 they were VND 475bn, VND 19bn and VND 156bn.
- Volume, capacity and working hours were compared on an average day.
  H2 2024 has 184 days and H1 2025 has 181 days.
- The three focus hubs were compared with the other seven hubs.
  The other seven hubs served as a control group.
- Parcel mix was checked by route, size and payment type.
- Vendors were compared on share, on time rate, first attempt failure and cost per shipment.
- The findings were presented in a Power BI report with five pages.
  DAX measures provide the period values, the percentage changes and the change labels.

## Key findings

All figures compare H2 2024 with H1 2025.
Vendor names come from the dataset.

1. **Most of the increase came from a higher cost per shipment.**
   VND 110bn of the VND 150bn rise came from this effect.
   Higher volume added VND 40bn.
   Cost per shipment rose 20.4% to VND 120,370.
2. **Outsourcing was the largest driver of the increase.**
   It added VND 76.0bn, which is 50.7% of the rise.
   VND 65.91bn of this came from sending more parcels to vendors.
   VND 10.09bn came from a higher unit cost.
3. **The bottleneck sat in the three focus hubs.**
   They ran at 108.7% of capacity in H1 2025.
   The other seven hubs ran at 95.2%.
   On an average day, shipments at the three hubs rose 18.1%.
   On an average day, their capacity was 5,403 parcels instead of 6,549 (down 17.5%).
   They outsourced 2,470 parcels a day, up 198.2%.
4. **The three hubs received more interprovincial parcels, but urban parcels slowed too.**
   The interprovincial share at the three hubs rose from 35% to 45%.
   The other seven hubs held at 35%.
   Urban parcels at the three hubs took longer, from 1.95 to 2.35 days.
   Urban parcels at the other seven hubs stayed at 1.95 days.
5. **The three hubs cleared parcels more slowly, despite more staff and hours.**
   Each working hour delivered 5.93 internal parcels, down from 7.40.
   The other seven hubs moved from 8.03 to 7.91.
   Riders at the three hubs rose from 35 to 41 per hub a day.
   Overtime rose from 7.5% to 22.5% of working hours.
   The first attempt failure rate rose from 8.0% to 14.0%.
   The backlog rose from 109 to 366 parcels per hub per day.
6. **Spending rose, but on time delivery barely improved.**
   The network on time rate rose from 93.1% to 94.0%.
   LocalPartner Network took the largest share of outsourced parcels, at 43.8%.
   Its on time rate fell from 91.8% to 89.5%.
7. **There was no shift towards more expensive vendors.**
   The share going to FastShip Express, the most expensive vendor, fell from 45.6% to 35.9%.
   Cost per shipment rose at all three vendors, by between 7.4% and 9.3%.

## Recommendations

These recommendations are the analyst's view.
They have not been implemented.

1. **Establish what changed at the three focus hubs from January 2025.**
   This should cover capacity planning and rider recruitment in particular.
   If capacity was cut for a reason that can be fixed, it should be restored.
   Owner: the focus hub managers.
   Every metric at the three hubs shifted in January 2025.
2. **Reduce failed deliveries at the three hubs.**
   The first step is to record the reason for every failed attempt.
   The aim is to bring the first attempt failure rate down from 14.0% to around 8.0%.
   That was the H2 2024 level.
   Owner: the focus hub managers.
3. **Review how interprovincial parcels are allocated.**
   The review should ask why only these three hubs took on more of them from January 2025.
   It should also ask whether that should continue.
   Owner: the network planning team.
   At the three hubs, interprovincial parcels were outsourced at 38.3% in H1 2025.
   Urban parcels were outsourced at 22.5%.
4. **Set an on time target for LocalPartner Network in the meantime.**
   Urgent parcels should go to FastShip Express.
   Owner: the vendor management team.
   The on time rate at LocalPartner Network fell from 91.8% to 89.5%.
   FastShip Express held at 95.5%.

## Evidence level

This section follows the evidence level stated in the report.

**Confident.**
The analysis is confident about where the extra cost went.
It is confident that the bottleneck sat in the three focus hubs.
It is also confident that those hubs cleared parcels more slowly.
These points come directly from the data, with the other seven hubs as a control group.

**Less certain.**
It is not clear whether the capacity shortfall or the slower clearance came first.
Every metric at the three hubs changed in the same month, January 2025.
The link to on time performance is also uncertain.
The three hubs were already behind in H2 2024, at 91.0% against 93.8%.

**Not yet tested.**
The analysis has not yet tested what changed at the three hubs from January 2025.
It has not tested the reasons for failed deliveries.
Address quality and transport costs are also untested.

## Report pages

The full report is in [report/CS2_report.pdf](report/CS2_report.pdf).
It has five pages.
The images below show each page as exported.

### 1. Executive Summary

Why did delivery cost rise by VND 150bn while the on time rate barely moved?

![Executive Summary page](images/page_01.png)

### 2. Cost

Where did the extra VND 150bn go?

![Cost page](images/page_02.png)

### 3. Capacity

Did the whole network run out of space, or only some hubs?

![Capacity page](images/page_03.png)

### 4. Focus hubs

Why did the 3 focus hubs fill up from January 2025?

![Focus hubs page](images/page_04.png)

### 5. Service

Did the extra spend buy better delivery?

![Service page](images/page_05.png)

## SQL

The queries are in [sql/cs2_queries.sql](sql/cs2_queries.sql).
They run on PostgreSQL against the schema `case2_logistic`.
The file is organised in six parts, in this order.

1. **Checks.**
   These confirm the period values.
   They reconcile total cost with its five components.
   They also confirm total shipments.
2. **Cost.**
   These measure the increase in each cost component.
   They also compare outsourced and internal shipments and their unit costs.
3. **Capacity.**
   These measure network capacity, utilisation, staffing, overtime and productivity on an average day.
4. **Hubs.**
   These compare hubs on utilisation, backlog, misroutes and outsourced share.
   They then compare the three focus hubs with the other seven hubs.
5. **Service.**
   These measure the on time rate by hub group and for the whole network.
   They also compare vendor performance.
6. **Version 2.**
   These are queries added for the second version of the report.
   They cover parcel mix, interprovincial and urban routes, failed deliveries, backlog, productivity by hub group and a monthly timeline.

Each query has a comment that states its expected result.
The queries join fact tables to dimension tables.
Shares use conditional sums, so the denominator stays as all shipments.
Daily averages divide by the number of distinct dates.
The window function `lag()` gives the change between the two periods.

## Tools

- SQL on PostgreSQL
- Power BI
- DAX

## Notes on data

The dataset was supplied for training purposes.
It is not included in this repository.
The Power BI file is not included either.
The data describes a training scenario, not a real company.
It covers a last mile delivery network with 10 hubs and 3 outsourced vendors.
Amounts are in Vietnamese dong (VND).
The schema holds four fact tables and three dimension tables at day and hub level.
Hub and vendor names come from the dataset.
