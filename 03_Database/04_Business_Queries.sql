USE BananaRik;
GO

SELECT
    r.reservation_id,
    c.customer_name,
    c.phone,
    r.check_in,
    r.check_out,
    r.total_price,
    r.status,
    m.source_name
FROM Reservations AS r
INNER JOIN Customers AS c
    ON r.customer_id = c.customer_id
LEFT JOIN MarketingSources AS m
    ON r.source_id = m.source_id
ORDER BY r.check_in;

SELECT
    r.reservation_id,
    c.customer_name,
    r.total_price,
    COALESCE(SUM(p.amount), 0) AS total_paid,
    r.total_price - COALESCE(SUM(p.amount), 0) AS remaining_balance
FROM Reservations AS r
INNER JOIN Customers AS c
    ON r.customer_id = c.customer_id
LEFT JOIN Payments AS p
    ON r.reservation_id = p.reservation_id
WHERE r.status <> 'Cancelled'
GROUP BY
    r.reservation_id,
    c.customer_name,
    r.total_price
ORDER BY r.reservation_id;

SELECT
    COALESCE(m.source_name, N'לא ידוע') AS marketing_source,
    COUNT(r.reservation_id) AS total_reservations,
    SUM(r.total_price) AS booking_value,
    AVG(r.total_price) AS avg_booking_value
FROM Reservations AS r
LEFT JOIN MarketingSources AS m
    ON r.source_id = m.source_id
WHERE r.status IN ('Confirmed', 'Completed')
GROUP BY COALESCE(m.source_name, N'לא ידוע')
ORDER BY total_reservations DESC, booking_value DESC;

SELECT
    category,
    SUM(amount) AS total_expenses
FROM Expenses
GROUP BY category
ORDER BY total_expenses DESC;

SELECT
    YEAR(transaction_date) AS report_year,
    MONTH(transaction_date) AS report_month,
    SUM(income) AS total_income,
    SUM(expense) AS total_expenses,
    SUM(income) - SUM(expense) AS net_cash_flow
FROM (
    SELECT
        payment_date AS transaction_date,
        amount AS income,
        0 AS expense
    FROM Payments

    UNION ALL

    SELECT
        expense_date,
        0,
        amount
    FROM Expenses
) AS monthly_transactions
GROUP BY
    YEAR(transaction_date),
    MONTH(transaction_date)
ORDER BY
    report_year,
    report_month;

	SELECT
    ct.cleaning_id,
    c.cabin_name,
    ct.scheduled_date,
    ct.status,
    ct.assigned_to,
    ct.notes
FROM CleaningTasks AS ct
INNER JOIN Cabins AS c
    ON ct.cabin_id = c.cabin_id
WHERE ct.status = 'Pending'
ORDER BY ct.scheduled_date, c.cabin_name;

DECLARE @check_in DATE = '2027-01-15';
DECLARE @check_out DATE = '2027-01-18';

SELECT
    c.cabin_id,
    c.cabin_name
FROM Cabins AS c
WHERE c.is_active = 1
    AND @check_out > @check_in
    AND NOT EXISTS (
        SELECT 1
        FROM ReservationCabins AS rc
        INNER JOIN Reservations AS r
            ON rc.reservation_id = r.reservation_id
        WHERE rc.cabin_id = c.cabin_id
            AND r.status IN ('Confirmed', 'Pending', 'Completed')
            AND r.check_in < @check_out
            AND r.check_out > @check_in
    )
    AND NOT EXISTS (
        SELECT 1
        FROM AvailabilityBlocks AS ab
        WHERE ab.cabin_id = c.cabin_id
            AND ab.start_date < @check_out
            AND ab.end_date > @check_in
    )
ORDER BY c.cabin_id;

DECLARE @stay_date DATE = '2027-07-16';

SELECT TOP 1
    @stay_date AS stay_date,
    period_name,
    nightly_price,
    priority
FROM Pricing
WHERE @stay_date BETWEEN start_date AND end_date
    AND (
        day_type = 'All'
        OR
        (
            day_type = 'Weekend'
            AND DATEDIFF(DAY, '19000101', @stay_date) % 7 IN (4, 5)
        )
        OR
        (
            day_type = 'Weekday'
            AND DATEDIFF(DAY, '19000101', @stay_date) % 7 NOT IN (4, 5)
        )
    )
ORDER BY priority DESC, pricing_id;

DECLARE @arrival DATE = '2027-01-14';
DECLARE @departure DATE = '2027-01-17';
DECLARE @cabin_count INT = 2;

;WITH StayDates AS (
    SELECT @arrival AS stay_date
    WHERE @arrival < @departure AND @cabin_count > 0

    UNION ALL

    SELECT DATEADD(DAY, 1, stay_date)
    FROM StayDates
    WHERE DATEADD(DAY, 1, stay_date) < @departure
)

SELECT
    d.stay_date,
    p.period_name,
    p.nightly_price,
    @cabin_count AS cabin_count,
    p.nightly_price * @cabin_count AS daily_total,
    CASE
        WHEN COUNT(p.nightly_price) OVER () = COUNT(*) OVER ()
        THEN SUM(p.nightly_price * @cabin_count) OVER ()
    END AS total_booking_price
FROM StayDates AS d
OUTER APPLY (
    SELECT TOP 1
        period_name,
        nightly_price
    FROM Pricing
    WHERE d.stay_date BETWEEN start_date AND end_date
        AND (
            day_type = 'All'
            OR (
                day_type = 'Weekend'
                AND DATEDIFF(DAY, '19000101', d.stay_date) % 7 IN (4, 5)
            )
            OR (
                day_type = 'Weekday'
                AND DATEDIFF(DAY, '19000101', d.stay_date) % 7 NOT IN (4, 5)
            )
        )
    ORDER BY priority DESC, pricing_id
) AS p
ORDER BY d.stay_date
OPTION (MAXRECURSION 0);

