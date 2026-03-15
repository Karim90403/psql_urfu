set search_path to postgres, hr, public;

-- Task 1

SELECT 
    CONCAT_WS(' ', p.last_name, p.first_name, p.middle_name) AS fio,
    p.dob,
    EXTRACT(YEAR FROM AGE(CURRENT_DATE, p.dob)) AS years
FROM employee e
JOIN person p ON e.person_id = p.person_id
WHERE EXTRACT(YEAR FROM AGE(CURRENT_DATE, p.dob)) > 65;

-- Task 2
SELECT COUNT(*) AS count
FROM position
 WHERE pos_id NOT IN (SELECT DISTINCT pos_id FROM employee WHERE pos_id IS NOT NULL);


-- Task 3

WITH project_members AS (
    SELECT
        p.project_id,
        UNNEST(COALESCE(p.employees_id, '{}'::INT[])) AS emp_id
    FROM hr.projects p

    UNION

    SELECT
        p.project_id,
        p.assigned_id AS emp_id
    FROM hr.projects p
    WHERE p.assigned_id IS NOT NULL
)
SELECT
    p.name,
    p.employees_id,
    p.assigned_id,
    COUNT(DISTINCT pm.emp_id) AS emp_count
FROM hr.projects p
LEFT JOIN project_members pm
    ON pm.project_id = p.project_id
GROUP BY p.project_id, p.name, p.employees_id, p.assigned_id;

-- TASK 4

WITH salary_history AS (
    SELECT
        es.emp_id,
        es.salary,
        LAG(es.salary) OVER (
            PARTITION BY es.emp_id
            ORDER BY es.effective_from, es.order_id
        ) AS prev_salary
    FROM hr.employee_salary es
)
SELECT
    sh.emp_id,
    sh.salary,
    sh.prev_salary,
    ROUND((sh.salary - sh.prev_salary) * 100 / sh.prev_salary, 0)::INT AS change_percent
FROM salary_history sh
WHERE sh.prev_salary IS NOT NULL
  AND sh.salary = sh.prev_salary * 1.25;


-- TASK 5

SELECT 
    EXTRACT(YEAR FROM created_at) AS year,
    ROUND(AVG(amount), 2) AS avg_amount
FROM projects
GROUP BY year
ORDER BY avg_amount DESC;


-- TASK 6

WITH all_salaries AS (
    SELECT 
        es.emp_id,
        es.salary,
        p.first_name,
        p.middle_name,
        p.last_name
    FROM employee_salary es
    JOIN employee e ON es.emp_id = e.emp_id
    JOIN person p ON e.person_id = p.person_id
),
min_max AS (
    SELECT MIN(salary) AS min_sal, MAX(salary) AS max_sal FROM all_salaries
)
SELECT CONCAT_WS(' ', last_name, first_name, middle_name) AS fio, salary
FROM all_salaries, min_max
WHERE salary = min_max.min_sal
UNION ALL
SELECT CONCAT_WS(' ', last_name, first_name, middle_name), salary
FROM all_salaries, min_max
WHERE salary = min_max.max_sal
ORDER BY salary DESC;

-- TASK 7

WITH current_salary AS (
    SELECT 
        emp_id,
        salary,
        ROW_NUMBER() OVER (PARTITION BY emp_id ORDER BY effective_from DESC) AS rn
    FROM employee_salary
)
SELECT 
    cs.emp_id,
    cs.salary,
    COALESCE((SELECT STRING_AGG(gs.grade::text, ', ') 
     FROM grade_salary gs
     WHERE cs.salary BETWEEN gs.min_salary AND gs.max_salary), '') AS grades_as_string
FROM current_salary cs
WHERE cs.rn = 1;


-- TASK 8
CREATE OR REPLACE VIEW employee_full_info_v2 AS
WITH current_salary AS (
    SELECT DISTINCT ON (es.emp_id)
        es.emp_id,
        es.salary
    FROM hr.employee_salary es
    ORDER BY es.emp_id, es.effective_from DESC, es.order_id DESC
),
project_members AS (
    SELECT
        p.project_id,
        UNNEST(COALESCE(p.employees_id, '{}'::INT[])) AS emp_id
    FROM hr.projects p

    UNION

    SELECT
        p.project_id,
        p.assigned_id AS emp_id
    FROM hr.projects p
    WHERE p.assigned_id IS NOT NULL
),
projects_by_employee AS (
    SELECT
        pm.emp_id,
        ARRAY_AGG(DISTINCT pm.project_id ORDER BY pm.project_id) AS project_ids
    FROM project_members pm
    GROUP BY pm.emp_id
)
SELECT
    CONCAT_WS(' ', pr.last_name, pr.first_name, pr.middle_name) AS "фио",
    pos.pos_title AS "должность",
    s.unit_title AS "подразделение",
    EXTRACT(YEAR FROM AGE(CURRENT_DATE, pr.dob))::INT AS "кол-во лет",
    (
        EXTRACT(YEAR FROM AGE(CURRENT_DATE, e.hire_date))::INT * 12
        + EXTRACT(MONTH FROM AGE(CURRENT_DATE, e.hire_date))::INT
    ) AS "кол-во месяцев",
    cs.salary AS "оклад",
    COALESCE(pbe.project_ids, '{}'::INT[]) AS "массив с проектами"
FROM hr.employee e
JOIN hr.person pr
    ON pr.person_id = e.person_id
JOIN hr."position" pos
    ON pos.pos_id = e.pos_id
LEFT JOIN hr.structure s
    ON s.unit_id = pos.unit_id
LEFT JOIN current_salary cs
    ON cs.emp_id = e.emp_id
LEFT JOIN projects_by_employee pbe
    ON pbe.emp_id = e.emp_id;
    

-- TASK 8 check
SELECT *
FROM employee_full_info_v2
LIMIT 20;

