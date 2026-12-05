/* тестовий датасет створений для перевірки планів та індексу, створений за допомогою ШІ
SaaS subscriptions: Licence allocation — synthetic dataset PERF100K v1

ЯК ЗАВАНТАЖИТИ
1. Відкрити тестову базу saas_test у pgAdmin -> Query Tool.
2. Таблиці з виправленого schema.sql вже мають існувати.
3. Відкрити цей файл і виконати його ПОВНІСТЮ.
4. Потім запускати queries.sql та досліджувати плани виконання.

Додається рівно 100 000 рядків seat_allocations: 7 400 активних
і 92 600 звільнених призначень. Один рядок — історія одного призначення:
allocated_at фіксує видачу, released_at — його звільнення.
Супровідні дані: 200 організацій, 20 менеджерів, 20 000 працівників,
3 тарифи, 6 версій тарифів, 200 підписок, 1 020 періодів,
280 записів змін кількості місць та 1 000 запрошень.

Існуючі бізнес-дані не змінюються. Усі ID створюють наявні SERIAL-поля.
Сталі зовнішні позначення цього набору: домени perf100k-NNN.example.test,
коди тарифів PERF100K_... та ключі запрошень PERF100K:INV:....
Наявність цих позначень блокує повторне завантаження до будь-якої вставки.
У разі помилки вся вставка відкочується; якщо редактор залишив транзакцію
відкритою після помилки, виконати ROLLBACK; перед наступними командами.

Модель і припущення:
- 100 працівників у кожній організації, по 5 призначень на працівника;
- перші 4 цикли завершено, п'ятий містить поточні й завершені призначення;
- історичні призначення одного працівника не перекриваються;
- ліміти 100, 120 або 150; початковий ліміт 100, збільшення відображені
  в subscription_seat_changes та кількості місць п'ятого періоду;
- є повні, частково зайняті та порожні підписки, expired/canceled-статуси,
  suspended-організації, неактивні працівники й неоплачені продовження;
- активне призначення потребує активних працівника, організації,
  підписки та чинного підтвердженого оплаченого періоду;
- pending-запрошення не займають місць;
- наявні обмеження не вимикаються; нові постійні індекси не додаються.

Дати відносні до часу одного завантаження. Чинні оплачені періоди
активних призначень закінчуються через 15 днів після завантаження.
Для порівняння індексів використовувати той самий завантажений набір.

ШІ: ChatGPT/Codex, 01.12.2026. Запит користувачки:
«создай датасет на 100000 подій щоб я могла його добавить в базу».
Генератор, припущення й перевірки слід включити до розкриття допомоги ШІ
та перевірити командою у власному PostgreSQL.
*/

BEGIN;

DO $$
BEGIN
    IF to_regclass('public.seat_allocations') IS NULL
       OR to_regclass('public.employees') IS NULL THEN
        RAISE EXCEPTION 'Спочатку виконайте виправлений schema.sql у цій базі.';
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.organizations
        WHERE domain LIKE 'perf100k-%.example.test'
    ) OR EXISTS (
        SELECT 1 FROM public.plans
        WHERE code IN ('PERF100K_BASIC', 'PERF100K_PRO', 'PERF100K_ENTERPRISE')
    ) OR EXISTS (
        SELECT 1 FROM public.account_managers
        WHERE email LIKE 'manager-%@perf100k.example.test'
    ) OR EXISTS (
        SELECT 1 FROM public.employees
        WHERE email LIKE '%@perf100k-%.example.test'
    ) OR EXISTS (
        SELECT 1 FROM public.invitations
        WHERE idempotency_key LIKE 'PERF100K:INV:%'
    ) THEN
        RAISE EXCEPTION 'Набір PERF100K вже існує або його позначення зайняті. Дані не додано повторно.';
    END IF;
END
$$;

CREATE TEMP TABLE perf100k_settings ON COMMIT DROP AS
SELECT date_trunc('second', CURRENT_TIMESTAMP) AS loaded_at;

-- Профілі повторюються по 20 організацій кожного типу.
CREATE TEMP TABLE perf100k_org_specs ON COMMIT DROP AS
SELECT
    org_no,
    (org_no - 1) % 10 AS profile_no,
    1 + (org_no - 1) % 20 AS manager_no,
    1 + (org_no - 1) % 3 AS plan_no,
    1 + (org_no - 1) % 2 AS version_no,
    CASE (org_no - 1) % 10
        WHEN 2 THEN 120 WHEN 3 THEN 150
        WHEN 8 THEN 120 WHEN 9 THEN 150
        ELSE 100
    END AS seat_limit,
    CASE (org_no - 1) % 10
        WHEN 0 THEN 100 WHEN 1 THEN 90 WHEN 2 THEN 70
        WHEN 3 THEN 30 WHEN 9 THEN 80
        ELSE 0
    END AS active_target
FROM generate_series(1, 200) AS g(org_no);

INSERT INTO public.account_managers (full_name, email, is_active)
SELECT
    'Тестовий менеджер ' || lpad(manager_no::TEXT, 2, '0'),
    'manager-' || lpad(manager_no::TEXT, 2, '0') || '@perf100k.example.test',
    TRUE
FROM generate_series(1, 20) AS g(manager_no)
ORDER BY manager_no;

INSERT INTO public.organizations (name, domain, status, created_at)
SELECT
    'Тестова компанія ' || lpad(os.org_no::TEXT, 3, '0'),
    'perf100k-' || lpad(os.org_no::TEXT, 3, '0') || '.example.test',
    CASE WHEN os.profile_no = 7 THEN 'suspended' ELSE 'active' END,
    cfg.loaded_at - INTERVAL '160 days'
FROM perf100k_org_specs AS os
CROSS JOIN perf100k_settings AS cfg
ORDER BY os.org_no;

INSERT INTO public.plans (code, name, description)
VALUES
    ('PERF100K_BASIC', 'PERF100K Basic', 'Синтетичний тариф для перевірок і планів запитів'),
    ('PERF100K_PRO', 'PERF100K Pro', 'Синтетичний тариф для перевірок і планів запитів'),
    ('PERF100K_ENTERPRISE', 'PERF100K Enterprise', 'Синтетичний тариф для перевірок і планів запитів');

CREATE TEMP TABLE perf100k_plan_map ON COMMIT DROP AS
SELECT p.plan_id, v.plan_no, v.base_price
FROM (
    VALUES (1, 'PERF100K_BASIC', 10.00::NUMERIC),
           (2, 'PERF100K_PRO', 15.00::NUMERIC),
           (3, 'PERF100K_ENTERPRISE', 25.00::NUMERIC)
) AS v(plan_no, plan_code, base_price)
JOIN public.plans AS p ON p.code = v.plan_code;

INSERT INTO public.plan_versions (
    plan_id, version_number, price_per_seat_usd,
    min_seats, max_seats, effective_from, is_current
)
SELECT
    pm.plan_id,
    ver.version_no,
    pm.base_price * CASE WHEN ver.version_no = 1 THEN 1.00 ELSE 1.20 END,
    1,
    1000,
    cfg.loaded_at - CASE WHEN ver.version_no = 1
        THEN INTERVAL '365 days' ELSE INTERVAL '200 days' END,
    ver.version_no = 2
FROM perf100k_plan_map AS pm
CROSS JOIN generate_series(1, 2) AS ver(version_no)
CROSS JOIN perf100k_settings AS cfg
ORDER BY pm.plan_no, ver.version_no;

CREATE TEMP TABLE perf100k_org_map ON COMMIT DROP AS
SELECT os.*, o.organization_id, am.manager_id, pv.plan_version_id
FROM perf100k_org_specs AS os
JOIN public.organizations AS o
    ON o.domain = 'perf100k-' || lpad(os.org_no::TEXT, 3, '0') || '.example.test'
JOIN public.account_managers AS am
    ON am.email = 'manager-' || lpad(os.manager_no::TEXT, 2, '0') || '@perf100k.example.test'
JOIN perf100k_plan_map AS pm ON pm.plan_no = os.plan_no
JOIN public.plan_versions AS pv
    ON pv.plan_id = pm.plan_id AND pv.version_number = os.version_no;

INSERT INTO public.employees (
    organization_id, full_name, email, org_role,
    membership_status, joined_at, removed_at
)
SELECT
    om.organization_id,
    'Працівник ' || lpad(om.org_no::TEXT, 3, '0') || '-' || lpad(emp.employee_no::TEXT, 3, '0'),
    'employee-' || lpad(emp.employee_no::TEXT, 3, '0')
        || '@perf100k-' || lpad(om.org_no::TEXT, 3, '0') || '.example.test',
    CASE WHEN emp.employee_no = 1 THEN 'org_admin' ELSE 'member' END,
    CASE
        WHEN om.profile_no = 0 OR emp.employee_no <= 90 THEN 'active'
        WHEN emp.employee_no <= 95 THEN 'suspended'
        ELSE 'removed'
    END,
    cfg.loaded_at - INTERVAL '150 days',
    CASE WHEN om.profile_no <> 0 AND emp.employee_no >= 96
        THEN cfg.loaded_at - INTERVAL '2 days' ELSE NULL END
FROM perf100k_org_map AS om
CROSS JOIN generate_series(1, 100) AS emp(employee_no)
CROSS JOIN perf100k_settings AS cfg
ORDER BY om.org_no, emp.employee_no;

CREATE TEMP TABLE perf100k_employee_map ON COMMIT DROP AS
SELECT om.org_no, om.organization_id, emp.employee_no, e.employee_id, e.membership_status
FROM perf100k_org_map AS om
CROSS JOIN generate_series(1, 100) AS emp(employee_no)
JOIN public.employees AS e
    ON e.organization_id = om.organization_id
   AND e.email = 'employee-' || lpad(emp.employee_no::TEXT, 3, '0')
       || '@perf100k-' || lpad(om.org_no::TEXT, 3, '0') || '.example.test';

CREATE UNIQUE INDEX ON perf100k_employee_map (organization_id, employee_no);

INSERT INTO public.subscriptions (
    organization_id, plan_version_id, account_manager_id,
    current_seat_limit, status, created_at
)
SELECT
    om.organization_id,
    om.plan_version_id,
    om.manager_id,
    om.seat_limit,
    CASE om.profile_no WHEN 5 THEN 'expired' WHEN 6 THEN 'canceled' ELSE 'active' END,
    cfg.loaded_at - INTERVAL '140 days'
FROM perf100k_org_map AS om
CROSS JOIN perf100k_settings AS cfg
ORDER BY om.org_no;

CREATE TEMP TABLE perf100k_subscription_map ON COMMIT DROP AS
SELECT om.*, s.subscription_id
FROM perf100k_org_map AS om
JOIN public.subscriptions AS s ON s.organization_id = om.organization_id;

INSERT INTO public.subscription_periods (
    subscription_id, starts_at, ends_at, seats_paid,
    payment_confirmed, payment_confirmation_ref
)
SELECT
    sm.subscription_id,
    cfg.loaded_at - INTERVAL '135 days' + (cy.cycle_no - 1) * INTERVAL '30 days',
    CASE
        WHEN cy.cycle_no = 5 AND sm.profile_no IN (5, 8)
            THEN cfg.loaded_at - INTERVAL '1 day'
        WHEN cy.cycle_no = 5 AND sm.profile_no = 6
            THEN cfg.loaded_at - INTERVAL '2 days'
        ELSE cfg.loaded_at - INTERVAL '135 days' + cy.cycle_no * INTERVAL '30 days'
    END,
    CASE WHEN cy.cycle_no = 5 THEN sm.seat_limit ELSE 100 END,
    TRUE,
    'PERF100K:PAY:' || sm.org_no || ':' || cy.cycle_no
FROM perf100k_subscription_map AS sm
CROSS JOIN generate_series(1, 5) AS cy(cycle_no)
CROSS JOIN perf100k_settings AS cfg
ORDER BY sm.org_no, cy.cycle_no;

-- Для профілю 8 попередній оплачений період завершився; продовження
-- очікує оплати. У цьому неоплаченому періоді призначень немає.
INSERT INTO public.subscription_periods (
    subscription_id, starts_at, ends_at, seats_paid,
    payment_confirmed, payment_confirmation_ref
)
SELECT
    sm.subscription_id,
    cfg.loaded_at - INTERVAL '1 day',
    cfg.loaded_at + INTERVAL '29 days',
    sm.seat_limit,
    FALSE,
    NULL
FROM perf100k_subscription_map AS sm
CROSS JOIN perf100k_settings AS cfg
WHERE sm.profile_no = 8;

INSERT INTO public.subscription_seat_changes (
    subscription_id, changed_by_manager_id, previous_seats,
    new_seats, change_type, effective_at, reason
)
SELECT
    sm.subscription_id, sm.manager_id, 0, 100, 'initial',
    cfg.loaded_at - INTERVAL '140 days', 'PERF100K: початкова кількість місць'
FROM perf100k_subscription_map AS sm
CROSS JOIN perf100k_settings AS cfg;

INSERT INTO public.subscription_seat_changes (
    subscription_id, changed_by_manager_id, previous_seats,
    new_seats, change_type, effective_at, reason
)
SELECT
    sm.subscription_id, sm.manager_id, 100, sm.seat_limit, 'upgrade',
    cfg.loaded_at - INTERVAL '15 days', 'PERF100K: збільшення з п''ятого періоду'
FROM perf100k_subscription_map AS sm
CROSS JOIN perf100k_settings AS cfg
WHERE sm.seat_limit > 100;

-- 200 організацій * 100 працівників * 5 циклів = 100 000 рядків.
WITH allocation_rows AS (
    SELECT
        sm.subscription_id,
        em.employee_id,
        sm.organization_id,
        admin.employee_id AS assigned_by_employee_id,
        cy.cycle_no,
        sm.profile_no,
        em.membership_status,
        cfg.loaded_at - INTERVAL '135 days'
            + (cy.cycle_no - 1) * INTERVAL '30 days'
            + em.employee_no * INTERVAL '1 second' AS allocated_at,
        CASE
            WHEN cy.cycle_no < 5
                THEN cfg.loaded_at - INTERVAL '135 days'
                    + cy.cycle_no * INTERVAL '30 days' - INTERVAL '1 day'
                    + em.employee_no * INTERVAL '1 second'
            WHEN em.employee_no <= sm.active_target THEN NULL
            WHEN em.membership_status = 'removed' THEN cfg.loaded_at - INTERVAL '2 days'
            WHEN sm.profile_no IN (5, 8) THEN cfg.loaded_at - INTERVAL '1 day'
            ELSE cfg.loaded_at - INTERVAL '2 days'
        END AS released_at
    FROM perf100k_subscription_map AS sm
    JOIN perf100k_employee_map AS em ON em.organization_id = sm.organization_id
    JOIN perf100k_employee_map AS admin
        ON admin.organization_id = sm.organization_id AND admin.employee_no = 1
    CROSS JOIN generate_series(1, 5) AS cy(cycle_no)
    CROSS JOIN perf100k_settings AS cfg
)
INSERT INTO public.seat_allocations (
    subscription_id, employee_id, organization_id, assigned_by_employee_id,
    allocated_at, released_at, release_reason
)
SELECT
    subscription_id, employee_id, organization_id, assigned_by_employee_id,
    allocated_at, released_at,
    CASE
        WHEN released_at IS NULL THEN NULL
        WHEN cycle_no < 5 THEN 'manual_release'
        WHEN membership_status = 'removed' THEN 'member_removed'
        WHEN profile_no IN (5, 8) THEN 'subscription_expired'
        ELSE 'manual_release'
    END
FROM allocation_rows
ORDER BY organization_id, employee_id, cycle_no;

INSERT INTO public.invitations (
    organization_id, invited_email, invited_by_employee_id,
    idempotency_key, status, created_at, processed_at
)
SELECT
    om.organization_id,
    CASE WHEN inv.invitation_no <= 2
        THEN 'employee-' || lpad((inv.invitation_no + 1)::TEXT, 3, '0')
        ELSE 'guest-' || inv.invitation_no END
        || '@perf100k-' || lpad(om.org_no::TEXT, 3, '0') || '.example.test',
    admin.employee_id,
    'PERF100K:INV:' || om.org_no || ':' || inv.invitation_no,
    CASE
        WHEN inv.invitation_no <= 2 THEN 'accepted'
        WHEN inv.invitation_no = 3 AND om.profile_no IN (0, 1, 2, 3, 4, 9) THEN 'pending'
        WHEN inv.invitation_no = 4 THEN 'expired'
        ELSE 'revoked'
    END,
    CASE
        WHEN inv.invitation_no <= 2 THEN cfg.loaded_at - INTERVAL '151 days'
        WHEN inv.invitation_no = 3 AND om.profile_no IN (0, 1, 2, 3, 4, 9)
            THEN cfg.loaded_at - INTERVAL '1 day'
        ELSE cfg.loaded_at - INTERVAL '12 days'
    END,
    CASE
        WHEN inv.invitation_no <= 2 THEN cfg.loaded_at - INTERVAL '150 days'
        WHEN inv.invitation_no = 3 AND om.profile_no IN (0, 1, 2, 3, 4, 9) THEN NULL
        WHEN inv.invitation_no = 4 THEN cfg.loaded_at - INTERVAL '3 days'
        ELSE cfg.loaded_at - INTERVAL '2 days'
    END
FROM perf100k_org_map AS om
JOIN perf100k_employee_map AS admin
    ON admin.organization_id = om.organization_id AND admin.employee_no = 1
CROSS JOIN generate_series(1, 5) AS inv(invitation_no)
CROSS JOIN perf100k_settings AS cfg
ORDER BY om.org_no, inv.invitation_no;

-- Ключові перевірки виконуються до COMMIT.
DO $$
DECLARE
    allocation_count BIGINT;
    active_count BIGINT;
BEGIN
    SELECT COUNT(*), COUNT(*) FILTER (WHERE sa.released_at IS NULL)
    INTO allocation_count, active_count
    FROM public.seat_allocations AS sa
    JOIN perf100k_org_map AS om ON om.organization_id = sa.organization_id;

    IF allocation_count <> 100000 OR active_count <> 7400 THEN
        RAISE EXCEPTION 'Неправильний обсяг: всього %, активних %; очікується 100000 і 7400.', allocation_count, active_count;
    END IF;

    IF (SELECT COUNT(*) FROM perf100k_org_map) <> 200
       OR (SELECT COUNT(*) FROM perf100k_employee_map) <> 20000
       OR (SELECT COUNT(*) FROM perf100k_subscription_map) <> 200 THEN
        RAISE EXCEPTION 'Кількість організацій, працівників або підписок не відповідає набору.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.seat_allocations AS sa
        JOIN perf100k_subscription_map AS sm ON sm.subscription_id = sa.subscription_id
        WHERE sa.released_at IS NULL
        GROUP BY sm.subscription_id, sm.seat_limit
        HAVING COUNT(*) > sm.seat_limit
    ) THEN
        RAISE EXCEPTION 'Виявлено перевищення ліміту місць.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.seat_allocations AS sa
        JOIN perf100k_subscription_map AS sm ON sm.subscription_id = sa.subscription_id
        JOIN public.subscriptions AS s ON s.subscription_id = sa.subscription_id
        JOIN public.employees AS e ON e.employee_id = sa.employee_id
        JOIN public.organizations AS o ON o.organization_id = sa.organization_id
        WHERE sa.released_at IS NULL
          AND (
              s.status <> 'active' OR e.membership_status <> 'active' OR o.status <> 'active'
              OR NOT EXISTS (
                  SELECT 1 FROM public.subscription_periods AS sp
                  WHERE sp.subscription_id = sa.subscription_id AND sp.payment_confirmed
                    AND sp.starts_at <= CURRENT_TIMESTAMP AND CURRENT_TIMESTAMP < sp.ends_at
              )
          )
    ) THEN
        RAISE EXCEPTION 'Активне призначення не відповідає умовам доступу.';
    END IF;

    RAISE NOTICE 'PERF100K: 100000 призначень, 7400 активних, 92600 звільнених. Перевірки пройдено.';
END
$$;

COMMIT;

-- Оновити статистику перед дослідженням планів. Постійні індекси не додаються.
ANALYZE public.organizations;
ANALYZE public.account_managers;
ANALYZE public.employees;
ANALYZE public.plans;
ANALYZE public.plan_versions;
ANALYZE public.subscriptions;
ANALYZE public.subscription_periods;
ANALYZE public.subscription_seat_changes;
ANALYZE public.invitations;
ANALYZE public.seat_allocations;

-- Підсумок тільки нового набору, без записів, які існували до завантаження.
WITH dataset_orgs AS (
    SELECT organization_id FROM public.organizations
    WHERE domain LIKE 'perf100k-%.example.test'
)
SELECT 'organizations' AS dataset_part, COUNT(*) AS row_count FROM dataset_orgs
UNION ALL
SELECT 'employees', COUNT(*) FROM public.employees
WHERE organization_id IN (SELECT organization_id FROM dataset_orgs)
UNION ALL
SELECT 'subscriptions', COUNT(*) FROM public.subscriptions
WHERE organization_id IN (SELECT organization_id FROM dataset_orgs)
UNION ALL
SELECT 'seat_allocations_total', COUNT(*) FROM public.seat_allocations
WHERE organization_id IN (SELECT organization_id FROM dataset_orgs)
UNION ALL
SELECT 'seat_allocations_active', COUNT(*) FROM public.seat_allocations
WHERE organization_id IN (SELECT organization_id FROM dataset_orgs) AND released_at IS NULL
UNION ALL
SELECT 'seat_allocations_released', COUNT(*) FROM public.seat_allocations
WHERE organization_id IN (SELECT organization_id FROM dataset_orgs) AND released_at IS NOT NULL;

-- ID організації для Q3 з фільтром: 100 працівників, 70 активних призначень,
-- 20 активних працівників без ліцензії. ID залежить від попередніх даних бази.
SELECT organization_id, name, domain
FROM public.organizations
WHERE domain = 'perf100k-003.example.test';
