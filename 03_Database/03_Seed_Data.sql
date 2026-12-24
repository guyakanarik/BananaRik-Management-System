USE BananaRik;
GO

INSERT INTO Cabins (cabin_name, is_active)
VALUES
    (N'בקתה 1', 1),
    (N'בקתה 2', 1),
    (N'בקתה 3', 1);

	SELECT *
FROM Cabins;

INSERT INTO MarketingSources (source_name)
VALUES
    (N'Weekend'),
    (N'Instagram'),
    (N'Facebook'),
    (N'Google'),
    (N'המלצה'),
    (N'לקוח חוזר'),
    (N'אתר BananaRik'),
    (N'אחר');

	SELECT *
FROM MarketingSources;

SELECT *
FROM MarketingSources
ORDER BY source_id;

INSERT INTO Customers (customer_name, phone, address)
VALUES
    (N'לקוח לדוגמה א', '0500000001', N'תל אביב'),
    (N'לקוח לדוגמה ב', '0500000002', N'חיפה'),
    (N'לקוח לדוגמה ג', '0500000003', N'הרצליה'),
    (N'לקוח לדוגמה ד', '0500000004', N'ירושלים'),
    (N'לקוח לדוגמה ה', '0500000005', NULL);

	SELECT *
FROM Customers
ORDER BY customer_id;

INSERT INTO Reservations
(customer_id, source_id, booking_date, check_in,
 check_out, total_price, status)
VALUES
    (1, 1, '2026-10-01', '2026-10-15', '2026-10-17', 1800, 'Completed'),
    (2, 2, '2026-10-05', '2026-10-20', '2026-10-23', 2400, 'Completed'),
    (3, 5, '2026-11-10', '2026-12-25', '2026-12-27', 3600, 'Confirmed'),
    (4, 3, '2026-11-15', '2026-12-28', '2026-12-30', 1600, 'Pending'),
    (5, NULL, '2026-11-20', '2026-12-10', '2026-12-12', 1400, 'Cancelled'),
    (1, 6, '2026-12-15', '2027-01-10', '2027-01-12', 1500, 'Confirmed');

	SELECT *
FROM Reservations
ORDER BY reservation_id;

INSERT INTO ReservationCabins (reservation_id, cabin_id)
VALUES
    (1, 1),
    (2, 2),
    (3, 1),
    (3, 2),
    (3, 3),
    (4, 2),
    (5, 3),
    (6, 1);

SELECT *
FROM ReservationCabins
ORDER BY reservation_id, cabin_id;

INSERT INTO Payments
(reservation_id, payment_date, amount, payment_type, payment_method)
VALUES
    (1, '2026-10-01', 500, 'Deposit', N'ביט'),
    (1, '2026-10-15', 1300, 'Final', N'מזומן'),
    (2, '2026-10-05', 600, 'Deposit', N'ביט'),
    (2, '2026-10-20', 1800, 'Final', N'העברה בנקאית'),
    (3, '2026-11-10', 1000, 'Deposit', N'העברה בנקאית'),
    (6, '2026-12-15', 400, 'Deposit', N'ביט');

SELECT *
FROM Payments
ORDER BY payment_id;

INSERT INTO Pricing
(period_name, start_date, end_date, day_type, nightly_price, priority)
VALUES
    (N'אמצע שבוע', '2027-01-01', '2027-12-31', 'Weekday', 600, 1),
    (N'סוף שבוע', '2027-01-01', '2027-12-31', 'Weekend', 850, 2),
    (N'חופשת הקיץ', '2027-07-01', '2027-08-31', 'All', 1000, 3),
    (N'תקופת חג לדוגמה', '2027-04-21', '2027-04-28', 'All', 1200, 4);

SELECT *
FROM Pricing
ORDER BY pricing_id;

INSERT INTO CleaningTasks
(cabin_id, scheduled_date, status, assigned_to, completed_at, notes)
VALUES
    (1, '2026-10-17', 'Completed', N'רבקה',
     '2026-10-17T12:30:00', N'ניקיון לאחר עזיבת אורחים'),

    (2, '2026-10-23', 'Completed', N'עובדת ניקיון',
     '2026-10-23T13:00:00', N'החלפת מצעים ומגבות'),

    (1, '2026-12-27', 'Pending', N'רבקה',
     NULL, N'ניקיון לקראת האורחים הבאים'),

    (2, '2026-12-27', 'Pending', N'עובדת ניקיון',
     NULL, NULL),

    (3, '2026-12-27', 'Pending', N'עובדת ניקיון',
     NULL, NULL);

SELECT *
FROM CleaningTasks
ORDER BY cleaning_id;

INSERT INTO Expenses
(expense_date, category, amount, description)
VALUES
    ('2026-10-05', N'חשמל ומים', 1200, N'תשלום חודשי'),
    ('2026-10-10', N'ניקיון', 800, N'תשלום לעובדת ניקיון'),
    ('2026-10-15', N'מוצרי אירוח', 450, N'יין, סבונים ופינוקים'),
    ('2026-10-20', N'שיווק', 600, N'פרסום באתר Weekend'),
    ('2026-11-05', N'חשמל ומים', 1100, N'תשלום חודשי'),
    ('2026-11-12', N'תחזוקה', 900, N'תחזוקת הבקתות'),
    ('2026-11-20', N'ניקיון', 700, N'תשלום לעובדת ניקיון'),
    ('2026-12-05', N'חשמל ומים', 1500, N'תשלום חודשי');

SELECT *
FROM Expenses
ORDER BY expense_id;

INSERT INTO AvailabilityBlocks
(cabin_id, start_date, end_date, reason, notes)
VALUES
    (1, '2023-10-08', '2023-12-31',
     N'מצב ביטחוני', N'סגירת המתחם'),

    (2, '2023-10-08', '2023-12-31',
     N'מצב ביטחוני', N'סגירת המתחם'),

    (3, '2023-10-08', '2023-12-31',
     N'מצב ביטחוני', N'סגירת המתחם'),

    (2, '2027-01-15', '2027-01-18',
     N'תחזוקה', N'טיפול תקופתי בבקתה');

SELECT *
FROM AvailabilityBlocks
ORDER BY block_id;