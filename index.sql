CREATE INDEX idx_employees_active_org
ON employees (organization_id)
WHERE membership_status = 'active';

EXPLAIN (ANALYZE, BUFFERS)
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

"Sort  (cost=3089.64..3115.33 rows=10276 width=118) (actual time=49.661..51.638 rows=9001.00 loops=1)"
"  Sort Key: o.organization_id, e.employee_id"
"  Sort Method: quicksort  Memory: 1622kB"
"  Buffers: shared hit=763"
"  ->  Hash Right Anti Join  (cost=1231.28..2404.90 rows=10276 width=118) (actual time=33.803..38.041 rows=9001.00 loops=1)"
"        Hash Cond: ((sa.subscription_id = s.subscription_id) AND (sa.employee_id = e.employee_id) AND (sa.organization_id = e.organization_id))"
"        Buffers: shared hit=763"
"        ->  Bitmap Heap Scan on seat_allocations sa  (cost=127.47..1217.11 rows=7464 width=12) (actual time=0.517..2.498 rows=7403.00 loops=1)"
"              Recheck Cond: (released_at IS NULL)"
"              Heap Blocks: exact=426"
"              Buffers: shared hit=447"
"              ->  Bitmap Index Scan on uq_one_active_seat_per_employee  (cost=0.00..125.60 rows=7464 width=0) (actual time=0.421..0.422 rows=7403.00 loops=1)"
"                    Index Searches: 1"
"                    Buffers: shared hit=21"
"        ->  Hash  (cost=816.93..816.93 rows=16393 width=122) (actual time=27.329..27.339 rows=16404.00 loops=1)"
"              Buckets: 32768  Batches: 1  Memory Usage: 2805kB"
"              Buffers: shared hit=316"
"              ->  Hash Left Join  (cost=14.30..816.93 rows=16393 width=122) (actual time=1.236..18.765 rows=16404.00 loops=1)"
"                    Hash Cond: (e.organization_id = s.organization_id)"
"                    Buffers: shared hit=316"
"                    ->  Hash Join  (cost=7.78..617.62 rows=16393 width=118) (actual time=0.342..12.732 rows=16404.00 loops=1)"
"                          Hash Cond: (e.organization_id = o.organization_id)"
"                          Buffers: shared hit=314"
"                          ->  Seq Scan on employees e  (cost=0.00..561.05 rows=18204 width=79) (actual time=0.044..6.467 rows=18204.00 loops=1)"
"                                Filter: (membership_status = 'active'::text)"
"                                Rows Removed by Filter: 1800"
"                                Buffers: shared hit=311"
"                          ->  Hash  (cost=5.51..5.51 rows=181 width=39) (actual time=0.120..0.123 rows=181.00 loops=1)"
"                                Buckets: 1024  Batches: 1  Memory Usage: 21kB"
"                                Buffers: shared hit=3"
"                                ->  Seq Scan on organizations o  (cost=0.00..5.51 rows=181 width=39) (actual time=0.022..0.073 rows=181.00 loops=1)"
"                                      Filter: (status = 'active'::text)"
"                                      Rows Removed by Filter: 20"
"                                      Buffers: shared hit=3"
"                    ->  Hash  (cost=4.51..4.51 rows=161 width=8) (actual time=0.132..0.133 rows=161.00 loops=1)"
"                          Buckets: 1024  Batches: 1  Memory Usage: 15kB"
"                          Buffers: shared hit=2"
"                          ->  Seq Scan on subscriptions s  (cost=0.00..4.51 rows=161 width=8) (actual time=0.048..0.090 rows=161.00 loops=1)"
"                                Filter: (status = 'active'::text)"
"                                Rows Removed by Filter: 40"
"                                Buffers: shared hit=2"
"Planning:"
"  Buffers: shared hit=33 read=1"
"Planning Time: 4.828 ms"
"Execution Time: 52.431 ms"