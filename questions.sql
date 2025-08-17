1. Find the top 5 artists with the most artworks displayed in museums, including their nationality, style, and the total number of works. Only consider artists born after 1800.
SELECT 
    a.full_name,
    a.nationality,
    a.style,
    COUNT(w.work_id) AS total_works
FROM 
    artist a
JOIN 
    work w ON a.artist_id = w.artist_id
JOIN 
    museum m ON w.museum_id = m.museum_id
WHERE 
    a.birth > 1800
GROUP BY 
    a.full_name, a.nationality, a.style
HAVING 
    COUNT(w.work_id) > 1
ORDER BY 
    total_works DESC
LIMIT 5;
2. Calculate the average discount percentage for each canvas size label, but only for sizes where the average regular price exceeds 500 and at least 10 products use that size.
WITH PriceData AS (
    SELECT 
        ps.size_id,
        cs.label,
        AVG(ps.regular_price) AS avg_regular_price,
        AVG(ps.sale_price) AS avg_sale_price,
        COUNT(ps.work_id) AS product_count
    FROM 
        product_size ps
    JOIN 
        canvas_size cs ON ps.size_id = cs.size_id
    GROUP BY 
        ps.size_id, cs.label
)
SELECT 
    label,
    ROUND( (avg_regular_price - avg_sale_price) / avg_regular_price * 100, 2 ) AS avg_discount_percentage,
    avg_regular_price,
    product_count
FROM 
    PriceData
WHERE 
    avg_regular_price > 500
    AND product_count >= 10
ORDER BY 
    avg_discount_percentage DESC;
3. Identify museums open on both Sundays and Mondays, listing artworks, artist names, and subjects, with artworks ranked by sale price within each museum.
SELECT 
    m.name AS museum_name,
    w.name AS work_name,
    a.full_name AS artist_name,
    s.subject,
    ps.sale_price,
    ROW_NUMBER() OVER (PARTITION BY m.museum_id ORDER BY ps.sale_price DESC) AS price_rank
FROM 
    museum m
JOIN 
    museum_hours mh1 ON m.museum_id = mh1.museum_id AND mh1.day = 'Sunday'
JOIN 
    museum_hours mh2 ON m.museum_id = mh2.museum_id AND mh2.day = 'Monday'
JOIN 
    work w ON m.museum_id = w.museum_id
JOIN 
    artist a ON w.artist_id = w.artist_id
LEFT JOIN 
    subject s ON w.work_id = s.work_id
LEFT JOIN 
    product_size ps ON w.work_id = ps.work_id
WHERE 
    ps.sale_price IS NOT NULL
ORDER BY 
    museum_name, price_rank;
4. For each artistic style, find the artist who lived the longest, and count their works with 'Portraits' as a subject. Only include styles with more than 5 artists.
WITH ArtistLifespan AS (
    SELECT 
        style,
        full_name,
        (death - birth) AS lifespan,
        artist_id,
        ROW_NUMBER() OVER (PARTITION BY style ORDER BY (death - birth) DESC) AS rn
    FROM 
        artist
    WHERE 
        death IS NOT NULL AND birth IS NOT NULL
),
StyleCounts AS (
    SELECT 
        style,
        COUNT(DISTINCT artist_id) AS artist_count
    FROM 
        artist
    GROUP BY 
        style
    HAVING 
        COUNT(DISTINCT artist_id) > 5
)
SELECT 
    al.style,
    al.full_name AS longest_lived_artist,
    al.lifespan,
    COUNT(s.work_id) AS portrait_works_count
FROM 
    ArtistLifespan al
JOIN 
    StyleCounts sc ON al.style = sc.style
LEFT JOIN 
    work w ON al.artist_id = w.artist_id
LEFT JOIN 
    subject s ON w.work_id = s.work_id AND s.subject = 'Portraits'
WHERE 
    al.rn = 1
GROUP BY 
    al.style, al.full_name, al.lifespan
ORDER BY 
    al.lifespan DESC;
4. Identify the most common subjects for artworks in each country, and compute their percentage relative to total works in the country. Limit to countries with more than 10 museums.
SELECT 
    m.country,
    s.subject,
    COUNT(s.work_id) AS subject_count,
    ROUND( COUNT(s.work_id) * 100.0 / 
        (SELECT COUNT(w2.work_id) 
         FROM work w2 
         JOIN museum m2 ON w2.museum_id = m2.museum_id 
         WHERE m2.country = m.country), 2 ) AS percentage
FROM 
    museum m
JOIN 
    work w ON m.museum_id = w.museum_id
JOIN 
    subject s ON w.work_id = s.work_id
GROUP BY 
    m.country, s.subject
HAVING 
    (SELECT COUNT(*) FROM museum m3 WHERE m3.country = m.country) > 10
ORDER BY 
    m.country, subject_count DESC;
5. For each artist, find the museum with most of their works, average weekday opening hours, and flag discounts.
SELECT 
    a.full_name,
    m.name AS primary_museum,
    COUNT(w.work_id) AS works_in_museum,
    AVG(
        CASE 
            WHEN mh.day NOT IN ('Saturday', 'Sunday') 
            THEN (STR_TO_DATE(mh.close, '%h:%i:%p') - STR_TO_DATE(mh.open, '%h:%i:%p')) / 3600 
            ELSE 0 
        END
    ) AS avg_weekday_hours,
    MAX(CASE WHEN ps.sale_price < ps.regular_price THEN 'Yes' ELSE 'No' END) AS has_discount
FROM 
    artist a
JOIN 
    work w ON a.artist_id = w.artist_id
JOIN 
    museum m ON w.museum_id = w.museum_id
LEFT JOIN 
    museum_hours mh ON m.museum_id = mh.museum_id
LEFT JOIN 
    product_size ps ON w.work_id = ps.work_id
GROUP BY 
    a.full_name, m.name
HAVING 
    COUNT(w.work_id) = (
        SELECT MAX(work_count)
        FROM (
            SELECT COUNT(w2.work_id) AS work_count
            FROM work w2
            WHERE w2.artist_id = a.artist_id
            GROUP BY w2.museum_id
        ) sub
    )
ORDER BY 
    works_in_museum DESC;
