-- Q1. Які працівники мають активні призначення в активних підписках?
SELECT
    o.organization_id,
    o.name AS organization_name,
    o.status AS organization_status,
    e.employee_id,
    e.full_name AS employee_name,
    e.email AS employee_email,
    e.membership_status,
    s.subscription_id,
    p.code AS plan_code,
    p.name AS plan_name,
    pv.version_number AS plan_version,
    sa.allocation_id,
    sa.allocated_at
FROM seat_allocations AS sa
JOIN subscriptions AS s
    ON s.subscription_id = sa.subscription_id
   AND s.organization_id = sa.organization_id
JOIN employees AS e
    ON e.employee_id = sa.employee_id
   AND e.organization_id = sa.organization_id
JOIN organizations AS o
    ON o.organization_id = sa.organization_id
JOIN plan_versions AS pv
    ON pv.plan_version_id = s.plan_version_id
JOIN plans AS p
    ON p.plan_id = pv.plan_id
WHERE sa.released_at IS NULL
  AND s.status = 'active'
ORDER BY o.organization_id, s.subscription_id, e.employee_id;


-- Q2. Скільки місць використано та залишилося в кожній активній підписці?
WITH active_usage AS (
    SELECT
        subscription_id,
        organization_id,
        COUNT(*) AS used_seats
    FROM seat_allocations
    WHERE released_at IS NULL
    GROUP BY subscription_id, organization_id
)
SELECT
    o.organization_id,
    o.name AS organization_name,
    o.status AS organization_status,
    s.subscription_id,
    s.current_seat_limit AS seat_limit,
    COALESCE(au.used_seats, 0) AS used_seats,
    s.current_seat_limit - COALESCE(au.used_seats, 0) AS free_seats,
    ROUND(
        100.0 * COALESCE(au.used_seats, 0)
        / NULLIF(s.current_seat_limit, 0),
        2
    ) AS utilization_pct
FROM subscriptions AS s
JOIN organizations AS o
    ON o.organization_id = s.organization_id
LEFT JOIN active_usage AS au
    ON au.subscription_id = s.subscription_id
   AND au.organization_id = s.organization_id
WHERE s.status = 'active'
ORDER BY o.organization_id, s.subscription_id;


-- Q3. Які активні працівники активних організацій не мають призначення
SELECT
    o.organization_id,
    o.name AS organization_name,
    e.employee_id,
    e.full_name AS employee_name,
    e.email AS employee_email,
    e.org_role,
    s.subscription_id AS active_subscription_id
FROM employees AS e
JOIN organizations AS o
    ON o.organization_id = e.organization_id
LEFT JOIN subscriptions AS s
    ON s.organization_id = e.organization_id
   AND s.status = 'active'
WHERE e.membership_status = 'active'
  AND o.status = 'active'
  AND NOT EXISTS (
      SELECT 1
      FROM seat_allocations AS sa
      WHERE sa.subscription_id = s.subscription_id
        AND sa.employee_id = e.employee_id
        AND sa.organization_id = e.organization_id
        AND sa.released_at IS NULL
  )
ORDER BY o.organization_id, e.employee_id;


-- Q4. Кому можна видати або перепризначити вільне місце зараз?
WITH active_usage AS (
    SELECT
        subscription_id,
        organization_id,
        COUNT(*) AS used_seats
    FROM seat_allocations
    WHERE released_at IS NULL
    GROUP BY subscription_id, organization_id
),
available_subscriptions AS (
    SELECT
        s.subscription_id,
        s.organization_id,
        s.current_seat_limit - COALESCE(au.used_seats, 0) AS free_seats
    FROM subscriptions AS s
    LEFT JOIN active_usage AS au
        ON au.subscription_id = s.subscription_id
       AND au.organization_id = s.organization_id
    WHERE s.status = 'active'
      AND s.current_seat_limit > COALESCE(au.used_seats, 0)
      AND EXISTS (
          SELECT 1
          FROM subscription_periods AS sp
          WHERE sp.subscription_id = s.subscription_id
            AND sp.payment_confirmed = TRUE
            AND sp.starts_at <= CURRENT_TIMESTAMP
            AND CURRENT_TIMESTAMP < sp.ends_at
      )
)
SELECT
    o.organization_id,
    o.name AS organization_name,
    av.subscription_id,
    e.employee_id,
    e.full_name AS employee_name,
    e.email AS employee_email,
    e.org_role,
    av.free_seats
FROM available_subscriptions AS av
JOIN organizations AS o
    ON o.organization_id = av.organization_id
JOIN employees AS e
    ON e.organization_id = av.organization_id
WHERE o.status = 'active'
  AND e.membership_status = 'active'
  AND NOT EXISTS (
      SELECT 1
      FROM seat_allocations AS sa
      WHERE sa.subscription_id = av.subscription_id
        AND sa.employee_id = e.employee_id
        AND sa.organization_id = e.organization_id
        AND sa.released_at IS NULL
  )
ORDER BY o.organization_id, av.subscription_id, e.employee_id;
