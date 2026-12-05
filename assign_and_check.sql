
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 1, 1, 1
WHERE (
    SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL
) < (
    SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active'
);

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 2, 1, 1
WHERE (
    SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL
) < (
    SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active'
);

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 3, 1, 1
WHERE (
    SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL
) < (
    SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active'
);

INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, 4, 1, 1
WHERE (
    SELECT COUNT(*) FROM seat_allocations WHERE subscription_id = 1 AND released_at IS NULL
) < (
    SELECT current_seat_limit FROM subscriptions WHERE subscription_id = 1 AND status = 'active'
);