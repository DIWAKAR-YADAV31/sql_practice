-- Employee Management System | PostgreSQL 15+
-- Clean, corrected version
-- Run the entire script in pgAdmin, DBeaver, or psql.

DROP SCHEMA IF EXISTS employee_mgmt CASCADE;
CREATE SCHEMA employee_mgmt;
SET search_path TO employee_mgmt, public;

-- =========================================================
-- 1. MASTER / TRANSACTION TABLES
-- =========================================================

CREATE TABLE departments (
    department_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    department_name VARCHAR(100) NOT NULL UNIQUE,
    cost_center VARCHAR(20) NOT NULL UNIQUE,
    location VARCHAR(100)
);

CREATE TABLE job_titles (
    job_title_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    title VARCHAR(100) NOT NULL UNIQUE,
    job_level SMALLINT NOT NULL CHECK (job_level BETWEEN 1 AND 10),
    min_salary NUMERIC(12,2) NOT NULL CHECK (min_salary >= 0),
    max_salary NUMERIC(12,2) NOT NULL CHECK (max_salary >= min_salary)
);

CREATE TABLE employees (
    employee_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_code VARCHAR(12) NOT NULL UNIQUE,
    first_name VARCHAR(60) NOT NULL,
    last_name VARCHAR(60) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    phone VARCHAR(30),
    date_of_birth DATE,
    hire_date DATE NOT NULL,
    employment_status VARCHAR(15) NOT NULL DEFAULT 'active'
        CHECK (employment_status IN ('active', 'on_leave', 'terminated')),
    termination_date DATE,
    CHECK (termination_date IS NULL OR termination_date >= hire_date)
);

CREATE TABLE employee_assignments (
    assignment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_id BIGINT NOT NULL
        REFERENCES employees(employee_id),
    department_id BIGINT NOT NULL
        REFERENCES departments(department_id),
    job_title_id BIGINT NOT NULL
        REFERENCES job_titles(job_title_id),
    manager_id BIGINT
        REFERENCES employees(employee_id),
    start_date DATE NOT NULL,
    end_date DATE,
    annual_salary NUMERIC(12,2) NOT NULL
        CHECK (annual_salary >= 0),
    CHECK (end_date IS NULL OR end_date >= start_date),
    CHECK (manager_id IS NULL OR manager_id <> employee_id),
    UNIQUE (employee_id, start_date)
);

CREATE TABLE attendance (
    attendance_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_id BIGINT NOT NULL
        REFERENCES employees(employee_id),
    work_date DATE NOT NULL,
    check_in TIME,
    check_out TIME,
    attendance_status VARCHAR(15) NOT NULL DEFAULT 'present'
        CHECK (attendance_status IN ('present', 'remote', 'absent', 'holiday')),
    CHECK (
        check_out IS NULL
        OR check_in IS NULL
        OR check_out >= check_in
    ),
    UNIQUE (employee_id, work_date)
);

CREATE TABLE leave_types (
    leave_type_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    leave_name VARCHAR(50) NOT NULL UNIQUE,
    annual_allowance NUMERIC(5,1) NOT NULL
        CHECK (annual_allowance >= 0),
    paid BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE leave_requests (
    leave_request_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_id BIGINT NOT NULL
        REFERENCES employees(employee_id),
    leave_type_id BIGINT NOT NULL
        REFERENCES leave_types(leave_type_id),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    requested_days NUMERIC(5,1) NOT NULL
        CHECK (requested_days > 0),
    status VARCHAR(15) NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'approved', 'rejected', 'cancelled')),
    reviewed_by BIGINT
        REFERENCES employees(employee_id),
    requested_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    review_note TEXT,
    CHECK (end_date >= start_date)
);

CREATE TABLE payroll_runs (
    payroll_run_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pay_period_start DATE NOT NULL,
    pay_period_end DATE NOT NULL,
    paid_on DATE,
    status VARCHAR(15) NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'approved', 'paid')),
    CHECK (pay_period_end >= pay_period_start),
    UNIQUE (pay_period_start, pay_period_end)
);

CREATE TABLE payroll_entries (
    payroll_entry_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payroll_run_id BIGINT NOT NULL
        REFERENCES payroll_runs(payroll_run_id)
        ON DELETE CASCADE,
    employee_id BIGINT NOT NULL
        REFERENCES employees(employee_id),
    base_pay NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (base_pay >= 0),
    bonus NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (bonus >= 0),
    deductions NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (deductions >= 0),
    net_pay NUMERIC(12,2)
        GENERATED ALWAYS AS (base_pay + bonus - deductions) STORED,
    UNIQUE (payroll_run_id, employee_id)
);

-- =========================================================
-- 2. INDEXES
-- =========================================================

CREATE INDEX ix_assignment_current
    ON employee_assignments(employee_id)
    WHERE end_date IS NULL;

CREATE INDEX ix_attendance_employee_date
    ON attendance(employee_id, work_date);

CREATE INDEX ix_leave_employee_status
    ON leave_requests(employee_id, status);

-- Only one current assignment is allowed per employee.
CREATE UNIQUE INDEX ux_employee_one_current_assignment
    ON employee_assignments(employee_id)
    WHERE end_date IS NULL;

-- =========================================================
-- 3. SAMPLE DATA
-- =========================================================

INSERT INTO departments
    (department_name, cost_center, location)
VALUES
    ('Engineering', 'CC-100', 'Bengaluru'),
    ('Human Resources', 'CC-200', 'Mumbai'),
    ('Finance', 'CC-300', 'Mumbai'),
    ('Sales', 'CC-400', 'Delhi');

INSERT INTO job_titles
    (title, job_level, min_salary, max_salary)
VALUES
    ('Chief Technology Officer', 9, 3000000, 6000000),
    ('Engineering Manager', 7, 1800000, 3500000),
    ('Software Engineer', 4, 700000, 1800000),
    ('HR Manager', 6, 1200000, 2400000),
    ('HR Associate', 3, 450000, 900000),
    ('Financial Analyst', 4, 650000, 1400000),
    ('Sales Executive', 3, 500000, 1200000);

INSERT INTO employees
    (employee_code, first_name, last_name, email, phone, date_of_birth, hire_date)
VALUES
    ('EMP-1001', 'Aarav', 'Mehta', 'aarav.mehta@acme.example', '+91-900000001', '1985-03-14', '2020-01-06'),
    ('EMP-1002', 'Diya', 'Shah', 'diya.shah@acme.example', '+91-900000002', '1990-11-21', '2021-04-12'),
    ('EMP-1003', 'Rohan', 'Kapoor', 'rohan.kapoor@acme.example', '+91-900000003', '1996-06-08', '2023-07-03'),
    ('EMP-1004', 'Nisha', 'Iyer', 'nisha.iyer@acme.example', '+91-900000004', '1988-01-26', '2020-08-17'),
    ('EMP-1005', 'Kabir', 'Malhotra', 'kabir.malhotra@acme.example', '+91-900000005', '1997-09-10', '2024-02-01'),
    ('EMP-1006', 'Meera', 'Nair', 'meera.nair@acme.example', '+91-900000006', '1993-12-03', '2022-05-23'),
    ('EMP-1007', 'Arjun', 'Rao', 'arjun.rao@acme.example', '+91-900000007', '1998-04-15', '2025-01-13');

INSERT INTO employee_assignments
    (employee_id, department_id, job_title_id, manager_id, start_date, annual_salary)
VALUES
    (1, 1, 1, NULL, '2020-01-06', 4200000),
    (2, 1, 2, 1, '2021-04-12', 2500000),
    (3, 1, 3, 2, '2023-07-03', 1150000),
    (4, 2, 4, NULL, '2020-08-17', 1800000),
    (5, 2, 5, 4, '2024-02-01', 720000),
    (6, 3, 6, NULL, '2022-05-23', 1050000),
    (7, 4, 7, NULL, '2025-01-13', 800000);

INSERT INTO leave_types
    (leave_name, annual_allowance, paid)
VALUES
    ('Annual Leave', 18, TRUE),
    ('Sick Leave', 10, TRUE),
    ('Unpaid Leave', 30, FALSE);

INSERT INTO leave_requests
    (employee_id, leave_type_id, start_date, end_date,
     requested_days, status, reviewed_by, review_note)
VALUES
    (3, 1, '2026-04-13', '2026-04-15', 3, 'approved', 2, 'Approved'),
    (5, 2, '2026-05-05', '2026-05-06', 2, 'approved', 4, 'Take care'),
    (7, 1, '2026-08-10', '2026-08-14', 5, 'pending', NULL, NULL);

INSERT INTO attendance
    (employee_id, work_date, check_in, check_out, attendance_status)
VALUES
    (1, '2026-07-20', '09:10', '18:05', 'present'),
    (2, '2026-07-20', '09:20', '18:15', 'present'),
    (3, '2026-07-20', '09:05', '18:00', 'remote'),
    (4, '2026-07-20', '09:12', '18:02', 'present'),
    (5, '2026-07-20', NULL, NULL, 'absent'),
    (6, '2026-07-20', '09:30', '18:45', 'present'),
    (7, '2026-07-20', '09:15', '18:10', 'remote'),
    (1, '2026-07-21', '09:08', '18:07', 'present'),
    (2, '2026-07-21', '09:25', '18:20', 'present'),
    (3, '2026-07-21', '09:00', '18:10', 'present'),
    (4, '2026-07-21', '09:10', '18:05', 'present'),
    (5, '2026-07-21', '09:40', '18:30', 'present'),
    (6, '2026-07-21', '09:20', '18:15', 'remote'),
    (7, '2026-07-21', NULL, NULL, 'absent');

INSERT INTO payroll_runs
    (pay_period_start, pay_period_end, paid_on, status)
VALUES
    ('2026-06-01', '2026-06-30', '2026-07-01', 'paid'),
    ('2026-07-01', '2026-07-31', NULL, 'approved');

INSERT INTO payroll_entries
    (payroll_run_id, employee_id, base_pay, bonus, deductions)
VALUES
    (1, 1, 350000, 30000, 40000),
    (1, 2, 208333.33, 15000, 25000),
    (1, 3, 95833.33, 8000, 10000),
    (1, 4, 150000, 12000, 18000),
    (1, 5, 60000, 5000, 6000),
    (1, 6, 87500, 10000, 9000),
    (1, 7, 66666.67, 25000, 7000),
    (2, 1, 350000, 0, 40000),
    (2, 2, 208333.33, 0, 25000),
    (2, 3, 95833.33, 0, 10000),
    (2, 4, 150000, 0, 18000),
    (2, 5, 60000, 0, 6000),
    (2, 6, 87500, 0, 9000),
    (2, 7, 66666.67, 0, 7000);

-- =========================================================
-- 4. REUSABLE VIEWS
-- =========================================================

CREATE VIEW v_current_employee_directory AS
SELECT
    e.employee_id,
    e.employee_code,
    e.first_name || ' ' || e.last_name AS employee_name,
    e.email,
    e.hire_date,
    e.employment_status,
    d.department_name,
    jt.title AS job_title,
    a.annual_salary,
    m.first_name || ' ' || m.last_name AS manager_name
FROM employees e
JOIN employee_assignments a
    ON a.employee_id = e.employee_id
   AND a.end_date IS NULL
JOIN departments d
    ON d.department_id = a.department_id
JOIN job_titles jt
    ON jt.job_title_id = a.job_title_id
LEFT JOIN employees m
    ON m.employee_id = a.manager_id;

CREATE VIEW v_leave_balance AS
SELECT
    e.employee_id,
    e.employee_code,
    e.first_name || ' ' || e.last_name AS employee_name,
    lt.leave_name,
    lt.annual_allowance,
    COALESCE(
        SUM(lr.requested_days) FILTER (
            WHERE lr.status = 'approved'
              AND EXTRACT(YEAR FROM lr.start_date) =
                  EXTRACT(YEAR FROM CURRENT_DATE)
        ),
        0
    ) AS used_days,
    lt.annual_allowance -
    COALESCE(
        SUM(lr.requested_days) FILTER (
            WHERE lr.status = 'approved'
              AND EXTRACT(YEAR FROM lr.start_date) =
                  EXTRACT(YEAR FROM CURRENT_DATE)
        ),
        0
    ) AS remaining_days
FROM employees e
CROSS JOIN leave_types lt
LEFT JOIN leave_requests lr
    ON lr.employee_id = e.employee_id
   AND lr.leave_type_id = lt.leave_type_id
GROUP BY
    e.employee_id,
    e.employee_code,
    e.first_name,
    e.last_name,
    lt.leave_name,
    lt.annual_allowance;

-- =========================================================
-- 5. REPORT QUERIES
-- =========================================================

-- A. Employee directory
SELECT *
FROM v_current_employee_directory
ORDER BY department_name, employee_name;

-- B. Department headcount, payroll cost, average salary
SELECT
    d.department_name,
    COUNT(a.employee_id) AS headcount,
    COALESCE(SUM(a.annual_salary), 0) AS annual_payroll,
    COALESCE(ROUND(AVG(a.annual_salary), 2), 0) AS average_salary
FROM departments d
LEFT JOIN employee_assignments a
    ON a.department_id = d.department_id
   AND a.end_date IS NULL
GROUP BY d.department_id, d.department_name
ORDER BY annual_payroll DESC, d.department_name;

-- C. Reporting hierarchy
WITH RECURSIVE org_chart AS (
    SELECT
        e.employee_id,
        e.first_name || ' ' || e.last_name AS employee_name,
        a.manager_id,
        0 AS depth,
        ARRAY[e.employee_id] AS path
    FROM employees e
    JOIN employee_assignments a
        ON a.employee_id = e.employee_id
       AND a.end_date IS NULL
    WHERE a.manager_id IS NULL

    UNION ALL

    SELECT
        e.employee_id,
        e.first_name || ' ' || e.last_name AS employee_name,
        a.manager_id,
        oc.depth + 1,
        oc.path || e.employee_id
    FROM employees e
    JOIN employee_assignments a
        ON a.employee_id = e.employee_id
       AND a.end_date IS NULL
    JOIN org_chart oc
        ON a.manager_id = oc.employee_id
)
SELECT
    repeat('  ', depth) || employee_name AS organization_structure,
    depth
FROM org_chart
ORDER BY path;

-- D. Leave balances
SELECT *
FROM v_leave_balance
ORDER BY employee_name, leave_name;

-- E. Attendance rate by employee for July 2026
SELECT
    e.employee_code,
    e.first_name || ' ' || e.last_name AS employee_name,
    COUNT(*) FILTER (
        WHERE a.attendance_status IN ('present', 'remote')
    ) AS attended_days,
    COUNT(*) AS recorded_days,
    ROUND(
        100.0 *
        COUNT(*) FILTER (
            WHERE a.attendance_status IN ('present', 'remote')
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS attendance_percent
FROM employees e
JOIN attendance a
    ON a.employee_id = e.employee_id
WHERE a.work_date >= DATE '2026-07-01'
  AND a.work_date < DATE '2026-08-01'
GROUP BY
    e.employee_id,
    e.employee_code,
    e.first_name,
    e.last_name
ORDER BY attendance_percent, employee_name;

-- F. Payroll history and month-over-month net-pay change
SELECT
    e.employee_code,
    e.first_name || ' ' || e.last_name AS employee_name,
    pr.pay_period_end,
    pe.net_pay,
    pe.net_pay -
        LAG(pe.net_pay) OVER (
            PARTITION BY e.employee_id
            ORDER BY pr.pay_period_end
        ) AS change_from_previous_run
FROM payroll_entries pe
JOIN payroll_runs pr
    ON pr.payroll_run_id = pe.payroll_run_id
JOIN employees e
    ON e.employee_id = pe.employee_id
ORDER BY employee_name, pr.pay_period_end;

-- G. Pending leave requests requiring manager action
SELECT
    lr.leave_request_id,
    e.first_name || ' ' || e.last_name AS employee_name,
    lt.leave_name,
    lr.start_date,
    lr.end_date,
    lr.requested_days,
    m.first_name || ' ' || m.last_name AS manager_name
FROM leave_requests lr
JOIN employees e
    ON e.employee_id = lr.employee_id
JOIN leave_types lt
    ON lt.leave_type_id = lr.leave_type_id
JOIN employee_assignments a
    ON a.employee_id = e.employee_id
   AND a.end_date IS NULL
LEFT JOIN employees m
    ON m.employee_id = a.manager_id
WHERE lr.status = 'pending'
ORDER BY lr.requested_at;
