-- транзакція: пояснення, очікувані результати і скріншоти у звіті, розділ "Transaction"
-- виконувати після schema.sql і seed_data.sql, кожну команду окремо

-- підготовка: активні місця у працівників 1 і 2 
DELETE FROM seat_allocations WHERE subscription_id = 1;
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
VALUES (1, 1, 1, 1), (1, 2, 1, 1);

-- стан (запускати до і після кожної частини)
SELECT allocation_id, employee_id, released_at, release_reason
FROM seat_allocations WHERE subscription_id = 1 ORDER BY allocation_id;


-- А. успішна транзакція: місце переходить від працівника 2 до працівника 4 
BEGIN;

UPDATE seat_allocations
SET released_at = NOW(), release_reason = 'manual_release'
WHERE subscription_id = 1 AND employee_id = 2 AND released_at IS NULL;

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
VALUES (1, 4, 1, 1);

COMMIT;


-- Б. невдала транзакція: UPDATE проходить, INSERT падає → ROLLBACK 
BEGIN;

UPDATE seat_allocations
SET released_at = NOW(), release_reason = 'manual_release'
WHERE subscription_id = 1 AND employee_id = 1 AND released_at IS NULL;

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
VALUES (1, 4, 1, 1);   -- працівник 4 вже має місце → помилка 23505

ROLLBACK;