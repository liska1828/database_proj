EXPLAIN (ANALYZE, BUFFERS)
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


"Sort  (cost=1432.94..1433.34 rows=161 width=102) (actual time=201.846..201.869 rows=161.00 loops=1)"
"  Sort Key: o.organization_id, s.subscription_id"
"  Sort Method: quicksort  Memory: 40kB"
"  Buffers: shared hit=452"
"  ->  Hash Join  (cost=1287.54..1427.04 rows=161 width=102) (actual time=198.745..199.092 rows=161.00 loops=1)"
"        Hash Cond: (s.organization_id = o.organization_id)"
"        Buffers: shared hit=452"
"        ->  Hash Right Join  (cost=1280.02..1416.27 rows=161 width=20) (actual time=196.043..196.174 rows=161.00 loops=1)"
"              Hash Cond: ((seat_allocations.subscription_id = s.subscription_id) AND (seat_allocations.organization_id = s.organization_id))"
"              Buffers: shared hit=449"
"              ->  HashAggregate  (cost=1273.09..1327.05 rows=5396 width=16) (actual time=188.549..188.610 rows=101.00 loops=1)"
"                    Group Key: seat_allocations.subscription_id, seat_allocations.organization_id"
"                    Batches: 1  Memory Usage: 161kB"
"                    Buffers: shared hit=447"
"                    ->  Bitmap Heap Scan on seat_allocations  (cost=127.47..1217.11 rows=7464 width=8) (actual time=50.286..182.835 rows=7403.00 loops=1)"
"                          Recheck Cond: (released_at IS NULL)"
"                          Heap Blocks: exact=426"
"                          Buffers: shared hit=447"
"                          ->  Bitmap Index Scan on uq_one_active_seat_per_employee  (cost=0.00..125.60 rows=7464 width=0) (actual time=49.379..49.380 rows=7403.00 loops=1)"
"                                Index Searches: 1"
"                                Buffers: shared hit=21"
"              ->  Hash  (cost=4.51..4.51 rows=161 width=12) (actual time=6.682..6.684 rows=161.00 loops=1)"
"                    Buckets: 1024  Batches: 1  Memory Usage: 15kB"
"                    Buffers: shared hit=2"
"                    ->  Seq Scan on subscriptions s  (cost=0.00..4.51 rows=161 width=12) (actual time=0.653..1.476 rows=161.00 loops=1)"
"                          Filter: (status = 'active'::text)"
"                          Rows Removed by Filter: 40"
"                          Buffers: shared hit=2"
"        ->  Hash  (cost=5.01..5.01 rows=201 width=46) (actual time=1.656..1.657 rows=201.00 loops=1)"
"              Buckets: 1024  Batches: 1  Memory Usage: 24kB"
"              Buffers: shared hit=3"
"              ->  Seq Scan on organizations o  (cost=0.00..5.01 rows=201 width=46) (actual time=0.039..0.207 rows=201.00 loops=1)"
"                    Buffers: shared hit=3"
"Planning:"
"  Buffers: shared hit=115 dirtied=5"
"Planning Time: 122.335 ms"
"Execution Time: 226.807 ms"

EXPLAIN (ANALYZE, BUFFERS)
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

"Sort  (cost=3089.64..3115.33 rows=10276 width=118) (actual time=426.410..427.754 rows=9001.00 loops=1)"
"  Sort Key: o.organization_id, e.employee_id"
"  Sort Method: quicksort  Memory: 1622kB"
"  Buffers: shared hit=763"
"  ->  Hash Right Anti Join  (cost=1231.28..2404.90 rows=10276 width=118) (actual time=346.619..352.866 rows=9001.00 loops=1)"
"        Hash Cond: ((sa.subscription_id = s.subscription_id) AND (sa.employee_id = e.employee_id) AND (sa.organization_id = e.organization_id))"
"        Buffers: shared hit=763"
"        ->  Bitmap Heap Scan on seat_allocations sa  (cost=127.47..1217.11 rows=7464 width=12) (actual time=1.092..3.560 rows=7403.00 loops=1)"
"              Recheck Cond: (released_at IS NULL)"
"              Heap Blocks: exact=426"
"              Buffers: shared hit=447"
"              ->  Bitmap Index Scan on uq_one_active_seat_per_employee  (cost=0.00..125.60 rows=7464 width=0) (actual time=0.802..0.803 rows=7403.00 loops=1)"
"                    Index Searches: 1"
"                    Buffers: shared hit=21"
"        ->  Hash  (cost=816.93..816.93 rows=16393 width=122) (actual time=319.670..319.678 rows=16404.00 loops=1)"
"              Buckets: 32768  Batches: 1  Memory Usage: 2805kB"
"              Buffers: shared hit=316"
"              ->  Hash Left Join  (cost=14.30..816.93 rows=16393 width=122) (actual time=1.857..175.236 rows=16404.00 loops=1)"
"                    Hash Cond: (e.organization_id = s.organization_id)"
"                    Buffers: shared hit=316"
"                    ->  Hash Join  (cost=7.78..617.62 rows=16393 width=118) (actual time=1.748..168.168 rows=16404.00 loops=1)"
"                          Hash Cond: (e.organization_id = o.organization_id)"
"                          Buffers: shared hit=314"
"                          ->  Seq Scan on employees e  (cost=0.00..561.05 rows=18204 width=79) (actual time=0.878..157.766 rows=18204.00 loops=1)"
"                                Filter: (membership_status = 'active'::text)"
"                                Rows Removed by Filter: 1800"
"                                Buffers: shared hit=311"
"                          ->  Hash  (cost=5.51..5.51 rows=181 width=39) (actual time=0.155..0.157 rows=181.00 loops=1)"
"                                Buckets: 1024  Batches: 1  Memory Usage: 21kB"
"                                Buffers: shared hit=3"
"                                ->  Seq Scan on organizations o  (cost=0.00..5.51 rows=181 width=39) (actual time=0.052..0.106 rows=181.00 loops=1)"
"                                      Filter: (status = 'active'::text)"
"                                      Rows Removed by Filter: 20"
"                                      Buffers: shared hit=3"
"                    ->  Hash  (cost=4.51..4.51 rows=161 width=8) (actual time=0.098..0.100 rows=161.00 loops=1)"
"                          Buckets: 1024  Batches: 1  Memory Usage: 15kB"
"                          Buffers: shared hit=2"
"                          ->  Seq Scan on subscriptions s  (cost=0.00..4.51 rows=161 width=8) (actual time=0.019..0.061 rows=161.00 loops=1)"
"                                Filter: (status = 'active'::text)"
"                                Rows Removed by Filter: 40"
"                                Buffers: shared hit=2"
"Planning:"
"  Buffers: shared hit=75 dirtied=1"
"Planning Time: 32.363 ms"
"Execution Time: 428.567 ms"
