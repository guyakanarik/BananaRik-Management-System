USE BananaRik;
GO

CREATE TABLE Customers (
    customer_id INT IDENTITY(1,1) PRIMARY KEY,
    customer_name NVARCHAR(100) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    address NVARCHAR(200)
);

GO

CREATE TABLE Cabins (
    cabin_id INT IDENTITY(1,1) PRIMARY KEY,
    cabin_name NVARCHAR(50) NOT NULL,
    is_active BIT NOT NULL DEFAULT 1
);

GO

CREATE TABLE MarketingSources (
    source_id INT IDENTITY(1,1) PRIMARY KEY,
    source_name NVARCHAR(50) NOT NULL UNIQUE
);

GO

CREATE TABLE Reservations (
    reservation_id INT IDENTITY(1,1) PRIMARY KEY,
    customer_id INT NOT NULL,
    source_id INT,
    booking_date DATE NOT NULL,
    check_in DATE NOT NULL,
    check_out DATE NOT NULL,
    total_price DECIMAL(10,2) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending',

    FOREIGN KEY (customer_id)
        REFERENCES Customers(customer_id),

    FOREIGN KEY (source_id)
        REFERENCES MarketingSources(source_id),

    CHECK (check_out > check_in),
    CHECK (total_price >= 0),
    CHECK (status IN ('Pending', 'Confirmed', 'Cancelled', 'Completed'))
);

GO

CREATE TABLE ReservationCabins (
    reservation_id INT NOT NULL,
    cabin_id INT NOT NULL,

    PRIMARY KEY (reservation_id, cabin_id),

    FOREIGN KEY (reservation_id)
        REFERENCES Reservations(reservation_id),

    FOREIGN KEY (cabin_id)
        REFERENCES Cabins(cabin_id)
);

GO

CREATE TABLE Payments (
    payment_id INT IDENTITY(1,1) PRIMARY KEY,
    reservation_id INT NOT NULL,
    payment_date DATE NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    payment_type VARCHAR(20) NOT NULL,
    payment_method NVARCHAR(30),

    FOREIGN KEY (reservation_id)
        REFERENCES Reservations(reservation_id),

    CHECK (amount > 0),
    CHECK (payment_type IN ('Deposit', 'Additional', 'Final'))
);

GO

CREATE TABLE Pricing (
    pricing_id INT IDENTITY(1,1) PRIMARY KEY,
    period_name NVARCHAR(50) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    day_type VARCHAR(20) NOT NULL,
    nightly_price DECIMAL(10,2) NOT NULL,
    priority INT NOT NULL DEFAULT 1,

    CHECK (end_date >= start_date),
    CHECK (nightly_price > 0),
    CHECK (priority > 0),
    CHECK (day_type IN ('Weekday', 'Weekend', 'All'))
);

GO

CREATE TABLE CleaningTasks (
    cleaning_id INT IDENTITY(1,1) PRIMARY KEY,
    cabin_id INT NOT NULL,
    scheduled_date DATE NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending',
    assigned_to NVARCHAR(100),
    completed_at DATETIME2,
    notes NVARCHAR(250),

    FOREIGN KEY (cabin_id)
        REFERENCES Cabins(cabin_id),

    CHECK (status IN ('Pending', 'In Progress', 'Completed'))
);

GO

CREATE TABLE Expenses (
    expense_id INT IDENTITY(1,1) PRIMARY KEY,
    expense_date DATE NOT NULL,
    category NVARCHAR(50) NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    description NVARCHAR(250),

    CHECK (amount > 0)
);

GO

CREATE TABLE AvailabilityBlocks (
    block_id INT IDENTITY(1,1) PRIMARY KEY,
    cabin_id INT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    reason NVARCHAR(100) NOT NULL,
    notes NVARCHAR(250),

    FOREIGN KEY (cabin_id)
        REFERENCES Cabins(cabin_id),

    CHECK (end_date > start_date)
);

GO

SELECT TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_NAME;