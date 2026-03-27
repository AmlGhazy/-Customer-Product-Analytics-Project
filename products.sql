/*
===============================================================================
View Name: report_products
Description:This view aggregates sales data at the product level, calculating key metrics 
-- such as total sales, quantity sold, number of orders and customers, 
-- product lifespan, recency, average selling price, and revenue indicators,
-- along with performance segmentation (High/Mid/Low performer).
===============================================================================
*/
CREATE OR ALTER VIEW report_products
as
with base_query as
(
/*----------------base_query-----------------------*/
/* Step 1: Combine sales data with product details */
select f.order_number,f.order_date,f.customer_key,f.sales_amount,f.quantity,
p.product_key,p.product_name,p.category,p.subcategory,p.cost
from fact_sales f
left join dim_products p
on f.product_key=p.product_key
where order_date is not null
)
,product_aggregation as
(
/*----------------Product Aggregation-----------------------*/
/* Step 2: Aggregate sales metrics and calculate product lifespan */
select product_key,product_name,category,subcategory,cost,order_date,
MAX(order_date) as last_sale_date,
count(distinct order_number) as total_orders,
count(distinct product_key) as total_products,
count(distinct customer_key) as total_customers,
sum(sales_amount) as total_sales,
sum(quantity) as total_quantity,
DATEDIFF(MONTH,min(order_date),max(order_date)) as life_span,
round(avg(cast(sales_amount as float)/nullif(quantity,0)),1) as avg_selling_price
from base_query
group by product_key,product_name,category,subcategory,cost,order_date
)
/* Step 3: Final selection with performance segmentation */
select product_key,
product_name,
category,
subcategory,
cost,
order_date,
last_sale_date,
DATEDIFF(MONTH,last_sale_date,MAX(last_sale_date) over()) as recency,
--Segment products based on total sales into High, Mid, or Low performers
case 
  when total_sales > 50000 THEN 'High-Performer'
  when total_sales >= 10000 THEN 'Mid-Range'
  else 'Low-Performer'
end as product_segment,
life_span,total_orders,
total_products,
total_sales,
total_quantity,
avg_selling_price,

--compute average order revenue
case when total_orders=0 then 0
else total_sales/total_orders
end as avg_order_value,
--compute average monthly revenue
case when life_span=0 then total_sales
else total_sales/life_span
end as avg_monthly_spend
from product_aggregation