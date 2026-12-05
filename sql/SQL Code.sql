	
with monthly_revenue as 
	(
	select
	gp.user_id, gpu.game_name, gpu.language,  gpu.age,
	date(date_trunc('month', payment_date)) as payment_month,
	sum(revenue_amount_usd) as total_revenue
	from project.games_payments gp
	left join project.games_paid_users gpu
	on gp.user_id = gpu.user_id
	group by 1,2,3,4,5
	),
user_metrics as
	(
	select *,
	--user_id, payment_month,
	--total_revenue,
	min(payment_month) over (partition by user_id) as first_month,
	date(payment_month - interval '1' month) as previos_calendar_month,
	date(payment_month + interval '1' month) as next_calendar_month,
	lag(total_revenue) over(partition by user_id order by payment_month) as previous_paid_month_revenue,
	lag(payment_month) over(partition by user_id order by payment_month) as previous_paid_month,
	lead(payment_month) over(partition by user_id order by payment_month) as next_paid_month
	from monthly_revenue mr
	),
final_metrics as 
	(
	select um.game_name,um.language, um.age,
	um.payment_month, 
	sum(total_revenue) as mrr,
	count(distinct user_id) as paid_users,
	count(distinct case when um.payment_month=um.first_month then um.user_id end ) as new_paid_user,
	sum( case when um.payment_month=um.first_month then um.total_revenue  end) as new_mrr,
	sum(um.total_revenue)/count(distinct um.user_id) as arppu,
	sum(case when um.previous_paid_month_revenue is not null
	and um.total_revenue > um.previous_paid_month_revenue
	then um.total_revenue - um.previous_paid_month_revenue
	end) as expansion_mrr,
	sum(case when um.previous_paid_month_revenue is not null
	and um.total_revenue < um.previous_paid_month_revenue
	then um.previous_paid_month_revenue - um.total_revenue
	end) as contraction_mrr,
	sum(case when um.next_paid_month is null or um.next_paid_month != um.next_calendar_month then 1 end ) as churned_users,
	sum(case when um.next_paid_month is null or um.next_paid_month != um.next_calendar_month then um.total_revenue end ) as churned_revenue
from  user_metrics um
	group by 1,2,3,4
	)
	select*,
	churned_users::numeric /lag(paid_users)over(order by payment_month) as churn_users_rate,
	churned_revenue/lag(mrr) over (order by payment_month) as churn_revenue_rate,
	1/(churned_users::numeric /lag(paid_users)over(order by payment_month ))as customer_lifetime,
	arppu * (1/churned_users::numeric /lag(paid_users)over(order by payment_month )) as customer_lifetime_value
	from final_metrics;






