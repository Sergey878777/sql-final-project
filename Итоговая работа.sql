 --ЗАДАНИЕ №1
 --Получите количество проектов, подписанных в 2023 году.
 --В результат вывести одно значение количества.
 
select count(*) as "Количество проектов за 2023 год"
from project
where extract (year from sign_date) = 2023

--ЗАДАНИЕ №2
--Получите общий возраст сотрудников, нанятых в 2022 году.
--Результат вывести одним значением в виде "... years ... month ... days"
--Использование более 2х функций для работы с типом данных дата и время будет являться ошибкой.

select sum(age(current_date, p.birthdate)) as "Возраст сотрудников, нанятых в 2022 году"
from person p
join employee e on e.person_id = p.person_id
where extract (year from e.hire_date) = 2022

--ЗАДАНИЕ №3
--Получите сотрудников, у которого фамилия начинается на М, всего в фамилии 8 букв и который работает дольше других.
--Если таких сотрудников несколько, выведите одного случайного.
--В результат выведите два столбца, в первом должны быть имя и фамилия через пробел, во втором дата найма. 

select concat(p.first_name, ' ', p.last_name) as "Имя и фамилия", e.hire_date as "Дата найма"
from person p
join employee e on e.person_id = p.person_id
where p.last_name like 'М%' and length(p.last_name) = 8
order by e.hire_date
limit 1

--ЗАДАНИЕ №4
--Получите среднее значение полных лет сотрудников, которые уволены и не задействованы на проектах.
--В результат вывести одно среднее значение. Если получаете null, то в результат нужно вывести 0.

select
	case
		when "Среднее значение полных лет" is null then 0
		else "Среднее значение полных лет"
	end
from(
	select avg(extract(year from age(e.dismissal_date, p.birthdate)))::int as "Среднее значение полных лет"
	from person p
	join employee e on e.person_id = p.person_id
	where e.dismissal_date is not null and e.employee_id not in(
		select project_manager_id
		from project
		)
	)

--ЗАДАНИЕ №5
--Чему равна сумма полученных платежей от контрагентов из Жуковский, Россия.
--В результат вывести одно значение суммы.

select sum(pp.amount) as "Сумма полученных платежей"
from country c 
join city c2 on c2.country_id = c.country_id
join address a on a.city_id = c2.city_id
join customer c3 on c3.address_id = a.address_id
join project p on p.customer_id = c3.customer_id
join project_payment pp on pp.project_id = p.project_id
where c.country_name = 'Россия' and c2.city_name = 'Жуковский' and pp.fact_transaction_timestamp is not null

--ЗАДАНИЕ №6
--Пусть руководитель проекта получает премию в 1% от стоимости завершенных проектов.
--Если взять завершенные проекты, какой руководитель проекта получит самый большой бонус?
--В результат нужно вывести идентификатор руководителя проекта, его ФИО и размер бонуса.
--Если таких руководителей несколько, предусмотреть вывод всех.

with project_bonuses as (
	select project_manager_id, sum(project_cost) * 0.01 as project_bonus
	from project
	where status = 'Завершен'
	group by project_manager_id),
max_project_bonuses as (
	select max(project_bonus) as max_project_bonus
	from project_bonuses)
select pb.project_manager_id as "Идентификатор", p.full_fio as "ФИО", mb.max_project_bonus as "Размер бонуса"
from person p  
join employee e on e.person_id = p.person_id
join project_bonuses pb on pb.project_manager_id = e.employee_id 
join max_project_bonuses mb on mb.max_project_bonus = pb.project_bonus

--ЗАДАНИЕ №7
--Получите накопительный итог планируемых авансовых платежей на каждый месяц в отдельности.
--Выведите в результат те даты планируемых платежей, которые идут после преодаления накопительной суммой значения в 30 000 000

with c_total as(
	select plan_payment_date, amount,
		sum (amount) over (partition by date_trunc('month', plan_payment_date) order by plan_payment_date) as c_sum
	from project_payment
	where payment_type = 'Авансовый'),
c_summa as(
	select plan_payment_date, c_sum,
		row_number() over (partition by date_trunc('month', plan_payment_date) order by plan_payment_date)
	from c_total 
	where c_sum > 30000000)
select plan_payment_date as "Дата планируемого платежа", c_sum as "Сумма"
from c_summa 
where row_number = 1

--ЗАДАНИЕ №8
--Используя рекурсию посчитайте сумму фактических окладов сотрудников из структурного подразделения с id равным 17 и всех дочерних подразделений.
--В результат вывести одно значение суммы.

with recursive c_1 as(
	select *
	from company_structure
	where unit_id = 17
	union all
	select c_2.*
	from company_structure c_2
	join c_1 on c_1.unit_id = c_2.parent_id 
)
select sum(ep.salary * ep.rate) as "Сумма фактических окладов"
from c_1
join position p on p.unit_id = c_1.unit_id
join employee_position ep on ep.position_id = p.position_id

--ЗАДАНИЕ №9
--Задание выполняется одним запросом.
--Сделайте сквозную нумерацию фактических платежей по проектам на каждый год в отдельности в порядке даты платежей.
--Получите платежи, сквозной номер которых кратен 5.
--Выведите скользящее среднее размеров платежей с шагом 2 строки назад и 2 строки вперед от текущей.
--Получите сумму скользящих средних значений.
--Получите сумму стоимости проектов на каждый год.
--Выведите в результат значение года (годов) и сумму проектов, где сумма проектов меньше, чем сумма скользящих средних значений.

with number_payments as(
	select project_id, fact_transaction_timestamp, extract(year from fact_transaction_timestamp) as year,
		row_number() over(partition by project_id 
		order by fact_transaction_timestamp) as pay_num,
		amount
	from project_payment
	where fact_transaction_timestamp is not null),
filtred_payments as(
	select *
	from number_payments
	where pay_num % 5 = 0),
moving_average as(
	select *,
	avg(amount) over(order by fact_transaction_timestamp
	rows between 2 preceding and 2 following) as mov_avg
	from filtred_payments),
sum_moving_averages as(
	select year, sum(mov_avg) over(order by fact_transaction_timestamp) as sum_mov_avg
	from moving_average),
project_costes as(
	select extract(year from sign_date) as year,
	sum(project_cost) as sum_cost
	from project
	group by extract(year from sign_date))
select pc.year as "Год", pc.sum_cost as "Сумма проектов"
from project_costes pc
join sum_moving_averages sma on sma.year = pc.year
where pc.sum_cost < sma.sum_mov_avg

--ЗАДАНИЕ №10
--Создайте материализованное представление, которое будет хранить отчет следующей структуры:
--идентификатор проекта
--название проекта
--дата последней фактической оплаты по проекту
--размер последней фактической оплаты
--ФИО руководителей проектов
--Названия контрагентов
--В виде строки названия типов работ по каждому контрагенту

create materialized view project_type_works as
with last_payments as(
	select p.customer_id, p.project_id, p.project_name, p.project_manager_id, pp.fact_transaction_timestamp, pp.amount,
	row_number()over(partition by p.project_id order by pp.fact_transaction_timestamp desc) as rn
	from project p 
	join project_payment pp on pp.project_id = p.project_id
	where pp.fact_transaction_timestamp is not null),
full_fio_person as(
	select lp.*, p.full_fio
	from person p
	join employee e on e.person_id = p.person_id
	join last_payments lp on lp.project_manager_id = e.employee_id
	where lp.rn = 1),
customer_type_work as (
	select c.customer_id, string_agg(tow.type_of_work_name, ', ') as type_work
	from type_of_work tow 
	join customer_type_of_work ctow on ctow.type_of_work_id  = tow.type_of_work_id
	join customer c on c.customer_id = ctow.customer_id
	group by c.customer_id)
select ffp.project_id as "Идентификатор проекта", 
	ffp.project_name as "Название проекта", 
	ffp.fact_transaction_timestamp::date as "Дата последней фактической оплаты", 
	ffp.amount as "Размер последней фактической оплаты",
	ffp.full_fio as "ФИО руководителей проектов",
	c.customer_name as "Названия контрагентов", 
	ctw.type_work as "Типы работ"
from full_fio_person ffp
join customer_type_work ctw on ctw.customer_id = ffp.customer_id
join customer c on c.customer_id = ctw.customer_id

	

