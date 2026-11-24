SELECT
    id,
    uuid,
    queue,
    LEFT(exception, 4000) AS error
FROM failed_jobs
ORDER BY failed_at DESC
LIMIT 5;