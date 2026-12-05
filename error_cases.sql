-- помилкові випадки: пояснення, очікувані результати і скріншоти у звіті, розділ "Error cases"
-- виконувати після schema.sql і seed_data.sql, кожен запит окремо (Auto commit увімкнений)

-- підготовка: ліміт 3, зайнято 3 місця (працівники 1, 2, 3) 
DELETE FROM seat_allocations WHERE subscription_id = 1;
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
VALUES (1, 1, 1, 1), (1, 2, 1, 1), (1, 3, 1, 1);

-- стан (запускати до і після кожного випадку)
SELECT s.current_seat_limit,
       COUNT(sa.*) FILTER (WHERE sa.released_at IS NULL) AS active_seats
FROM subscriptions s
LEFT JOIN seat_allocations sa ON sa.subscription_id = s.subscription_id
WHERE s.subscription_id = 1
GROUP BY s.current_seat_limit;


-- випадок 1: немає вільних місць
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 4, 1, 1
WHERE (SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL)
    < (SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active');


-- випадок 2: повторне призначення тій самій людині 
-- звільняємо місце працівника 3, щоб ліміт не заважав перевірці
UPDATE seat_allocations
SET released_at = NOW(), release_reason = 'manual_release'
WHERE subscription_id = 1 AND employee_id = 3 AND released_at IS NULL;

-- хто має місця
SELECT allocation_id, employee_id, allocated_at, released_at
FROM seat_allocations
WHERE subscription_id = 1
ORDER BY allocation_id;

-- спроба видати друге місце працівнику 2
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 2, 1, 1
WHERE (SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL)
    < (SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active');