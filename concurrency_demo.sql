-- порядок виконання кроків: у звіті розділ "Concurrency"

-- ВАРІАНТ З ЗАХИСТОМ (SELECT ... FOR UPDATE)
-- підготовка: виконати після schema.sql і seed_data.sql
DELETE FROM seat_allocations WHERE subscription_id = 1;
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
VALUES (1, 1, 1, 1), (1, 2, 1, 1);

-- T1
BEGIN;

SELECT subscription_id, current_seat_limit
FROM subscriptions
WHERE subscription_id = 1
FOR UPDATE;

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 3, 1, 1
WHERE (SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL)
    < (SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active');
COMMIT;

-- T2
BEGIN;

SELECT subscription_id, current_seat_limit
FROM subscriptions
WHERE subscription_id = 1
FOR UPDATE;

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 4, 1, 1
WHERE (SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL)
    < (SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active');

COMMIT;

-- перевірка
SELECT s.current_seat_limit,
       COUNT(sa.*) FILTER (WHERE sa.released_at IS NULL) AS active_seats
FROM subscriptions s
LEFT JOIN seat_allocations sa ON sa.subscription_id = s.subscription_id
WHERE s.subscription_id = 1
GROUP BY s.current_seat_limit;

-- ВАРІАНТ БЕЗ ЗАХИСТУ (для порівняння)
-- той самий сценарій, але БЕЗ SELECT ... FOR UPDATE у T1 і T2

-- підготовка
DELETE FROM seat_allocations WHERE subscription_id = 1;
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
VALUES (1, 1, 1, 1), (1, 2, 1, 1);

-- T1
BEGIN;

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 3, 1, 1
WHERE (SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL)
    < (SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active');

COMMIT;

-- T2
BEGIN;

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 4, 1, 1
WHERE (SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL)
    < (SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active');

COMMIT;