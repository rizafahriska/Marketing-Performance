--1. List all the users registered from Netherlands (NL)
SELECT
    user_id,
    media_source_id,
    register_at,
    country,
    age,
    gender,
    device_brand,
    device_model,
    device_type
FROM
    `data-analyst-test-418104.zippy_dataset.users`
WHERE
    country = 'NL'
ORDER BY
    media_source_id ASC;


--2. Installs from users registered on 25 January
SELECT
    i.user_id,
    u.country,
    i.transaction_id,
    i.install_at,
    i.campaign_id,
    i.total_purchase_value,
    i.total_revenue,
    i.total_user_payout
FROM
    `data-analyst-test-418104.zippy_dataset.installs` i
JOIN
    `data-analyst-test-418104.zippy_dataset.users` u
    ON i.user_id = u.user_id
WHERE
    DATE(u.register_at) = '2025-01-25';


--3. Media source & registered user count
SELECT
    ms.media_source,
    COUNT(u.user_id) AS register_count
FROM
    `data-analyst-test-418104.zippy_dataset.users` u
JOIN
    `data-analyst-test-418104.zippy_dataset.media_source` ms
    ON u.media_source_id = ms.id
GROUP BY
    ms.media_source
ORDER BY
    register_count DESC;


--4. Install metrics per register country
SELECT
    u.country,
    COUNT(i.transaction_id) AS install_count,
    COUNT(DISTINCT i.user_id) AS unique_user,
    COUNT(DISTINCT i.campaign_id) AS unique_campaign,
    SUM(i.total_purchase_value) AS total_purchase_value,
    SUM(i.total_revenue) AS total_revenue,
    SUM(i.total_user_payout) AS total_user_payout
FROM
    `data-analyst-test-418104.zippy_dataset.installs` i
JOIN
    `data-analyst-test-418104.zippy_dataset.users` u
    ON i.user_id = u.user_id
GROUP BY
    u.country
ORDER BY
    total_revenue DESC;


--5. Age grouping & install users
WITH user_age_group AS (
    SELECT
        user_id,
        CASE
            WHEN age < 18 THEN 'under_18'
            WHEN age BETWEEN 18 AND 24 THEN '18_to_24'
            WHEN age BETWEEN 25 AND 31 THEN '25_to_31'
            WHEN age BETWEEN 32 AND 40 THEN '32_to_40'
            WHEN age BETWEEN 41 AND 55 THEN '41_to_55'
            ELSE 'above_55'
        END AS age_group
    FROM
        `data-analyst-test-418104.zippy_dataset.users`
),
user_with_installs AS (
    SELECT DISTINCT
        user_id
    FROM
        `data-analyst-test-418104.zippy_dataset.installs`
)
SELECT
    uag.age_group,
    COUNT(DISTINCT uag.user_id) AS register_count,
    COUNT(DISTINCT i.user_id) AS install_count
FROM
    user_age_group uag
LEFT JOIN
    user_with_installs i
    ON uag.user_id = i.user_id
GROUP BY
    uag.age_group
ORDER BY
    register_count DESC;


--6. Daily register count & percentage breakdown
SELECT
    DATE(u.register_at) AS register_date,
    COUNT(*) AS register_count,
    CONCAT(
        CAST(
            ROUND(
                100 * SUM(CASE WHEN u.gender = 'Male' THEN 1 ELSE 0 END) / COUNT(*),
                2
            ) AS STRING
        ),
        '%'
    ) AS male_percentage,
    CONCAT(
        CAST(
            ROUND(
                100 * SUM(CASE WHEN u.gender = 'Female' THEN 1 ELSE 0 END) / COUNT(*),
                2
            ) AS STRING
        ),
        '%'
    ) AS female_percentage,
    CONCAT(
        CAST(
            ROUND(
                100 * SUM(CASE WHEN ms.media_source = 'organic' THEN 1 ELSE 0 END) / COUNT(*),
                2
            ) AS STRING
        ),
        '%'
    ) AS organic_percentage,
    CONCAT(
        CAST(
            ROUND(
                100 * SUM(CASE WHEN ms.media_source != 'organic' THEN 1 ELSE 0 END) / COUNT(*),
                2
            ) AS STRING
        ),
        '%'
    ) AS non_organic_percentage
FROM
    `data-analyst-test-418104.zippy_dataset.users` u
JOIN
    `data-analyst-test-418104.zippy_dataset.media_source` ms
    ON u.media_source_id = ms.id
GROUP BY
    register_date
ORDER BY
    register_date ASC;


--7. US device brand & model contribution
WITH us_user_counts AS (
    SELECT
        u.device_brand,
        u.device_model,
        COUNT(*) AS register_count
    FROM
        `data-analyst-test-418104.zippy_dataset.users` u
    WHERE
        u.country = 'US'
    GROUP BY
        u.device_brand,
        u.device_model
),
total_us_users AS (
    SELECT
        COUNT(*) AS total_count
    FROM
        `data-analyst-test-418104.zippy_dataset.users`
    WHERE
        country = 'US'
)
SELECT
    u.device_brand,
    u.device_model,
    u.register_count,
    CONCAT(
        ROUND(100 * u.register_count / t.total_count, 2),
        '%'
    ) AS contribution
FROM
    us_user_counts u,
    total_us_users t
ORDER BY
    ROUND(100 * u.register_count / t.total_count, 2) DESC;


--8. Top 3 media sources per register date (JSON array)
WITH register_data AS (
    SELECT
        DATE(u.register_at) AS register_date,
        ms.media_source,
        COUNT(*) AS register_count
    FROM
        `data-analyst-test-418104.zippy_dataset.users` u
    JOIN
        `data-analyst-test-418104.zippy_dataset.media_source` ms
        ON u.media_source_id = ms.id
    GROUP BY
        register_date,
        media_source
),
total_register_per_day AS (
    SELECT
        register_date,
        SUM(register_count) AS register_count
    FROM
        register_data
    GROUP BY
        register_date
),
ranked_sources AS (
    SELECT
        register_date,
        media_source,
        register_count,
        ROW_NUMBER() OVER (
            PARTITION BY register_date
            ORDER BY register_count DESC
        ) AS media_rank
    FROM
        register_data
),
top_3_sources AS (
    SELECT
        register_date,
        media_source,
        register_count
    FROM
        ranked_sources
    WHERE
        media_rank <= 3
),
top_3_aggregated AS (
    SELECT
        register_date,
        CONCAT(
            '[',
            STRING_AGG(
                '"' || media_source || '"',
                ',' ORDER BY register_count DESC
            ),
            ']'
        ) AS top_3_media_sources
    FROM
        top_3_sources
    GROUP BY
        register_date
)
SELECT
    t.register_date,
    t.register_count,
    a.top_3_media_sources
FROM
    total_register_per_day t
JOIN
    top_3_aggregated a
    ON t.register_date = a.register_date
ORDER BY
    t.register_date ASC;


--9. WITH registered_users AS (
    SELECT
        user_id,
        DATE(register_at) AS register_date
    FROM
        `data-analyst-test-418104.zippy_dataset.users`
),
first_installs AS (
    SELECT
        user_id,
        DATE(install_at) AS install_date,
        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY install_at
        ) AS rn
    FROM
        `data-analyst-test-418104.zippy_dataset.installs`
),
first_installs_filtered AS (
    SELECT
        f.user_id,
        f.install_date,
        r.register_date,
        DATE_DIFF(f.install_date, r.register_date, DAY) AS day_diff
    FROM
        first_installs f
    JOIN
        registered_users r
        ON f.user_id = r.user_id
    WHERE
        f.rn = 1
        AND DATE_DIFF(f.install_date, r.register_date, DAY) BETWEEN 0 AND 7
),
cohort_counts AS (
    SELECT
        register_date,
        day_diff,
        COUNT(DISTINCT user_id) AS install_count
    FROM
        first_installs_filtered
    GROUP BY
        register_date,
        day_diff
),
register_counts AS (
    SELECT
        DATE(register_at) AS register_date,
        COUNT(DISTINCT user_id) AS register_count
    FROM
        `data-analyst-test-418104.zippy_dataset.users`
    GROUP BY
        register_date
),
rolling_percentages AS (
    SELECT
        r.register_date,
        r.register_count,
        ROUND(SAFE_DIVIDE(SUM(CASE WHEN c.day_diff = 0 THEN c.install_count ELSE 0 END), r.register_count) * 100, 2) AS D0,
        ROUND(SAFE_DIVIDE(SUM(CASE WHEN c.day_diff <= 1 THEN c.install_count ELSE 0 END), r.register_count) * 100, 2) AS D1,
        ROUND(SAFE_DIVIDE(SUM(CASE WHEN c.day_diff <= 2 THEN c.install_count ELSE 0 END), r.register_count) * 100, 2) AS D2,
        ROUND(SAFE_DIVIDE(SUM(CASE WHEN c.day_diff <= 3 THEN c.install_count ELSE 0 END), r.register_count) * 100, 2) AS D3,
        ROUND(SAFE_DIVIDE(SUM(CASE WHEN c.day_diff <= 4 THEN c.install_count ELSE 0 END), r.register_count) * 100, 2) AS D4,
        ROUND(SAFE_DIVIDE(SUM(CASE WHEN c.day_diff <= 5 THEN c.install_count ELSE 0 END), r.register_count) * 100, 2) AS D5,
        ROUND(SAFE_DIVIDE(SUM(CASE WHEN c.day_diff <= 6 THEN c.install_count ELSE 0 END), r.register_count) * 100, 2) AS D6,
        ROUND(SAFE_DIVIDE(SUM(CASE WHEN c.day_diff <= 7 THEN c.install_count ELSE 0 END), r.register_count) * 100, 2) AS D7
    FROM
        register_counts r
    LEFT JOIN
        cohort_counts c
        ON r.register_date = c.register_date
    GROUP BY
        r.register_date,
        r.register_count
),
final_result AS (
    SELECT
        register_date,
        register_count,
        CONCAT(CAST(D0 AS STRING), '%') AS D0,
        CONCAT(CAST(D1 AS STRING), '%') AS D1,
        CONCAT(CAST(D2 AS STRING), '%') AS D2,
        CONCAT(CAST(D3 AS STRING), '%') AS D3,
        CONCAT(CAST(D4 AS STRING), '%') AS D4,
        CONCAT(CAST(D5 AS STRING), '%') AS D5,
        CONCAT(CAST(D6 AS STRING), '%') AS D6,
        CONCAT(CAST(D7 AS STRING), '%') AS D7
    FROM
        rolling_percentages
)
SELECT
    *
FROM
    final_result
ORDER BY
    register_date ASC;


--10. Percentile distribution of user earnings
WITH user_earnings AS (
    SELECT
        user_id,
        SUM(total_user_payout) AS earnings
    FROM
        `data-analyst-test-418104.zippy_dataset.installs`
    GROUP BY
        user_id
),
percentile_values AS (
    SELECT
        APPROX_QUANTILES(earnings, 100) AS percentiles
    FROM
        user_earnings
),
flattened AS (
    SELECT
        OFFSET AS percentile_label,
        percentiles[OFFSET] AS payout
    FROM
        percentile_values,
        UNNEST(percentiles) WITH OFFSET
)
SELECT
    CONCAT('P', CAST(percentile_label AS STRING)) AS percentile,
    ROUND(payout, 2) AS value
FROM
    flattened
ORDER BY
    percentile_label;
