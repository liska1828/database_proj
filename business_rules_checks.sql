-- перевірки бізнес-правил 3–5: пояснення і результати у звіті, розділ 4
-- виконувати після schema.sql і seed_data.sql, кожен запит окремо (Auto commit увімкнений)

-- підготовка: друга організація і її працівник 
INSERT INTO organizations (name, domain) VALUES ('Інша Компанія', 'insha.ua')
ON CONFLICT DO NOTHING;

INSERT INTO employees (organization_id, full_name, email)
SELECT organization_id, 'Олег Чужий', 'oleg@insha.ua'
FROM organizations WHERE domain = 'insha.ua'
ON CONFLICT DO NOTHING;


-- правило 3: підписка, працівник і адмін з однієї організації 
-- працівнику іншої організації видають місце з підписки організації 1
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, employee_id, 1, 1 FROM employees WHERE email = 'oleg@insha.ua';

-- те саме, але підставили organization_id працівника
INSERT INTO seat_allocations (subscription_id, employee_id, organization_id, assigned_by_employee_id)
SELECT 1, employee_id, organization_id, 1 FROM employees WHERE email = 'oleg@insha.ua';


-- правило 4: одна активна підписка на організацію 
INSERT INTO subscriptions (organization_id, plan_version_id, account_manager_id, current_seat_limit, status)
VALUES (1, 1, 1, 5, 'active');


--правило 5: підтверджена оплата має номер підтвердження
INSERT INTO subscription_periods (subscription_id, starts_at, ends_at, seats_paid, payment_confirmed, payment_confirmation_ref)
VALUES (1, NOW(), NOW() + INTERVAL '30 days', 3, TRUE, NULL);