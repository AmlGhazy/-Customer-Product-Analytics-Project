/*
===============================================================================
View Name: report_customers
Description: -- This view analyzes customer behavior by aggregating sales data at the customer level,
-- including key metrics such as total sales, order frequency, recency, lifespan,
-- and customer segmentation for business insights and decision-making.
===============================================================================
*/
CREATE OR ALTER VIEW report_customers
as
with base_query as
(
/*----------------base_query-----------------------*/
/* Step 1: Join sales with customer profiles and calculate current age*/
select f.order_number,
f.product_key,
f.order_date,
f.sales_amount,
f.quantity,
c.customer_key,
CONCAT(c.first_name,' ',c.last_name) as customer_name,
DATEDIFF(YEAR,c.birthdate,GETDATE()) as age
from fact_sales f
left join dim_customers c
on f.customer_key=c.customer_key
where order_date is not null
)
,customer_aggregation as
(
/*----------------Customer Aggregation-----------------------*/
/* Step 2: Summarize total spend and activity period per customer */
select customer_key,customer_name,age,
MAX(order_date) as last_order_date,
count(distinct order_number) as total_orders,
sum(sales_amount) as total_sales,
sum(quantity) as total_quantity,
count(distinct product_key) as total_products,
DATEDIFF(MONTH,min(order_date),max(order_date)) as life_span
from base_query
group by customer_key,customer_name,age
)
/* Step 3: Categorize customers into age groups and loyalty segments */
select customer_key,customer_name,age,
case 
  when age<20 then 'under 20'
  when age between 20 and 29 then '20-29'
  when age between 30 and 39 then '30-39'
  when age between 40 and 49 then '40-49'
  else '50 and above'
end as age_group,
/*-- Using dataset max date instead of GETDATE() to calculate recency,
-- ensuring accurate customer activity segmentation in historical datasets*/
DATEDIFF(MONTH,last_order_date,MAX(last_order_date) over()) as recency,
case 
  when DATEDIFF(MONTH,last_order_date,MAX(last_order_date) over()) <= 1 then 'Active'
  when DATEDIFF(MONTH,last_order_date,MAX(last_order_date) over()) <= 3 then 'Warm'
  else 'Churned'
end as recency_segment,
-- Segment customers based on total spending and relationship duration
case 
  when total_sales>5000 and life_span>=12 then 'VIP'
  when total_sales<=5000 and life_span>=12 then 'Regular'
  else 'NEW'
end as customer_segment,
total_orders,total_sales,total_quantity,total_products,
--compute average order value
case when total_orders=0 then 0
else total_sales/total_orders
end as avg_order_value,
--compute average monthly spend
case when life_span=0 then total_sales
else total_sales/life_span
end as avg_monthly_spend
from customer_aggregation

