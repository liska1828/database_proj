
INSERT INTO account_managers (full_name, email, is_active)
VALUES ('Олена Менеджер', 'olena@saas.com', TRUE);

INSERT INTO organizations (name, domain, status)
VALUES ('Ромашка Тех', 'romashka.ua', 'active');

INSERT INTO plans (code, name, description)
VALUES 
    ('BASIC', 'Базовий тариф', 'Основний функціонал'),
    ('PRO', 'Професійний тариф', 'Повний доступ для команди');

INSERT INTO plan_versions (plan_id, version_number, price_per_seat_usd, min_seats, max_seats, is_current)
VALUES (2, 1, 15.00, 1, 100, TRUE);

INSERT INTO subscriptions (organization_id, plan_version_id, account_manager_id, current_seat_limit, status)
VALUES (1, 1, 1, 3, 'active');

INSERT INTO subscription_periods (subscription_id, starts_at, ends_at, seats_paid, payment_confirmed, payment_confirmation_ref)
VALUES (1, NOW(), NOW() + INTERVAL '30 days', 3, TRUE, 'PAY-1001');

INSERT INTO subscription_seat_changes (subscription_id, changed_by_manager_id, previous_seats, new_seats, change_type, reason)
VALUES (1, 1, 0, 3, 'initial', 'Початкова покупка 3 ліцензій');

INSERT INTO employees (organization_id, full_name, email, org_role, membership_status)
VALUES 
    (1, 'Іван Адмін', 'ivan@romashka.ua', 'org_admin', 'active'),
    (1, 'Марія Коваленко', 'maria@romashka.ua', 'member', 'active'),
    (1, 'Петро Сидоренко', 'petro@romashka.ua', 'member', 'active'),
    (1, 'Анна Новак', 'anna@romashka.ua', 'member', 'active');