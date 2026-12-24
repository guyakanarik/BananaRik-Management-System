USE BananaRik;
GO

CREATE OR ALTER VIEW vw_ReservationBalances AS

SELECT
    r.reservation_id,
    c.customer_name,
    r.total_price,
    COALESCE(SUM(p.amount), 0) AS total_paid,
    r.total_price - COALESCE(SUM(p.amount), 0)
        AS remaining_balance
FROM Reservations AS r
INNER JOIN Customers AS c
    ON r.customer_id = c.customer_id
LEFT JOIN Payments AS p
    ON r.reservation_id = p.reservation_id
WHERE r.status <> 'Cancelled'
GROUP BY
    r.reservation_id,
    c.customer_name,
    r.total_price;
GO

SELECT *
FROM vw_ReservationBalances
ORDER BY reservation_id;

GO

CREATE OR ALTER VIEW vw_MonthlyFinancialSummary AS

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
    MONTH(transaction_date);
GO

SELECT *
FROM vw_MonthlyFinancialSummary
ORDER BY report_year, report_month;

GO

CREATE OR ALTER VIEW vw_MarketingPerformance AS

SELECT
    COALESCE(m.source_name, N'לא ידוע') AS marketing_source,
    COUNT(r.reservation_id) AS total_reservations,
    SUM(r.total_price) AS booking_value,
    AVG(r.total_price) AS avg_booking_value
FROM Reservations AS r
LEFT JOIN MarketingSources AS m
    ON r.source_id = m.source_id
WHERE r.status IN ('Confirmed', 'Completed')
GROUP BY
    COALESCE(m.source_name, N'לא ידוע');
GO

SELECT *
FROM vw_MarketingPerformance
ORDER BY total_reservations DESC, booking_value DESC;

GO

CREATE OR ALTER VIEW vw_ExpensesByCategory AS

SELECT
    category,
    SUM(amount) AS total_expenses
FROM Expenses
GROUP BY category;
GO

SELECT *
FROM vw_ExpensesByCategory
ORDER BY total_expenses DESC;

GO

CREATE OR ALTER VIEW vw_PendingCleaningTasks AS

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
WHERE ct.status = 'Pending';
GO

SELECT *
FROM vw_PendingCleaningTasks
ORDER BY scheduled_date, cabin_name;

GO

CREATE OR ALTER VIEW vw_ReservationsOverview AS

SELECT
    r.reservation_id,
    c.customer_name,
    c.phone,
    r.booking_date,
    r.check_in,
    r.check_out,
    DATEDIFF(DAY, r.check_in, r.check_out) AS total_nights,
    r.total_price,
    r.status,
    COALESCE(m.source_name, N'לא ידוע') AS marketing_source
FROM Reservations AS r
INNER JOIN Customers AS c
    ON r.customer_id = c.customer_id
LEFT JOIN MarketingSources AS m
    ON r.source_id = m.source_id;
GO

SELECT *
FROM vw_ReservationsOverview
ORDER BY check_in;