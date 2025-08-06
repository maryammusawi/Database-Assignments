-- STORED PROCEDURES
CREATE PROCEDURE ProcessOrder
    @customer_id INT,
    @order_date DATE,
    @items TABLE (product_id INT, quantity INT)
AS
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        
        INSERT INTO Orders (customer_id, order_date) 
        VALUES (@customer_id, @order_date);
        
        DECLARE @order_id INT = SCOPE_IDENTITY();
        
        INSERT INTO Order_Items (order_id, product_id, quantity, price)
        SELECT @order_id, i.product_id, i.quantity, p.price
        FROM @items i JOIN Products p ON i.product_id = p.product_id;
        
        UPDATE p
        SET stock_quantity = stock_quantity - i.quantity
        FROM Products p JOIN @items i ON p.product_id = i.product_id;
        
        COMMIT;
    END TRY
    BEGIN CATCH
        ROLLBACK;
    END CATCH
END;
GO

CREATE PROCEDURE BookClass
    @customer_id INT,
    @schedule_id INT
AS
BEGIN
    IF EXISTS (SELECT 1 FROM Schedules WHERE schedule_id = @schedule_id AND slots > 0)
    BEGIN
        INSERT INTO Bookings (customer_id, schedule_id) 
        VALUES (@customer_id, @schedule_id);
        
        UPDATE Schedules SET slots = slots - 1 
        WHERE schedule_id = @schedule_id;
    END
END;
GO

CREATE PROCEDURE ProcessReturn
    @order_id INT,
    @product_id INT,
    @quantity INT
AS
BEGIN
    INSERT INTO Returns (order_id, product_id, quantity) 
    VALUES (@order_id, @product_id, @quantity);
    
    UPDATE Products SET stock = stock + @quantity 
    WHERE product_id = @product_id;
END;
GO

-- FUNCTIONS
CREATE FUNCTION GetOrderTotal(@order_id INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
    RETURN (SELECT SUM(quantity * price) FROM Order_Items WHERE order_id = @order_id);
END;
GO

CREATE FUNCTION GetDiscount(@membership VARCHAR(20))
RETURNS DECIMAL(5,2)
AS
BEGIN
    RETURN CASE 
        WHEN @membership = 'Monthly' THEN 5.0
        WHEN @membership = 'Annual' THEN 10.0
        ELSE 0.0
    END;
END;
GO

CREATE FUNCTION IsClassAvailable(@schedule_id INT)
RETURNS BIT
AS
BEGIN
    RETURN (SELECT CASE WHEN slots > 0 THEN 1 ELSE 0 END FROM Schedules WHERE schedule_id = @schedule_id);
END;
GO

-- VIEW
CREATE VIEW CustomerReport AS
SELECT 
    c.customer_id,
    c.name,
    COUNT(o.order_id) AS orders,
    SUM(oi.quantity * oi.price) AS spent,
    COUNT(b.booking_id) AS classes
FROM Customers c
LEFT JOIN Orders o ON c.customer_id = o.customer_id
LEFT JOIN Order_Items oi ON o.order_id = oi.order_id
LEFT JOIN Bookings b ON c.customer_id = b.customer_id
GROUP BY c.customer_id, c.name;
GO
