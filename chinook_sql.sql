use chinook;
---------------------------------------
#SECTION 1: OBJECTIVE QUESTIONS
---------------------------------------


--------------------------------------------------------------------------------------
#Objective 1: Data Quality Audit (Missing Values & Duplicates)
--------------------------------------------------------------------------------------
-- 1.1 NULL Check (Include this result in the report)

SELECT 'Customer' AS Table_Name, COUNT(*) AS Total,
SUM(CASE WHEN company IS NULL THEN 1 ELSE 0 END) AS Null_Company 
FROM customer
UNION
SELECT 'Track', COUNT(*),
SUM(CASE WHEN composer IS NULL THEN 1 ELSE 0 END) 
FROM track;

-- 1.2 Duplicate Check (Run these, but only summarize the "0" result in the report)

SELECT email, COUNT(*) FROM customer GROUP BY email HAVING COUNT(*) > 1;
SELECT invoice_id, COUNT(*) FROM invoice GROUP BY invoice_id HAVING COUNT(*) > 1;


---------------------------------------------------------------------------------------------------------
#Objective 2: Find the top-selling tracks and top artist in the USA and identify their most famous genres.
---------------------------------------------------------------------------------------------------------
SELECT 
    t.name AS Track_Name, 
    ar.name AS Artist_Name, 
    g.name AS Genre_Name, 
    SUM(il.quantity) AS Total_Sold  -- This sums the sales into one number
FROM customer c
JOIN invoice i ON c.customer_id = i.customer_id
JOIN invoice_line il ON i.invoice_id = il.invoice_id
JOIN track t ON il.track_id = t.track_id
JOIN album al ON t.album_id = al.album_id
JOIN artist ar ON al.artist_id = ar.artist_id
JOIN genre g ON t.genre_id = g.genre_id
WHERE c.country = 'USA'
GROUP BY t.track_id, ar.name, g.name -- Grouping by ID ensures uniqueness
ORDER BY Total_Sold DESC, Track_Name ASC
LIMIT 10;

------------------------------------------------------------------------------------------------------------
#objective 3: What is the customer demographic breakdown (age, gender, location) of Chinook's customer base?
------------------------------------------------------------------------------------------------------------
SELECT 
    country AS Location, 
    COUNT(DISTINCT c.customer_id) AS Customer_Count, -- Added DISTINCT here
    SUM(total) AS Total_Revenue,
    ROUND(SUM(total) / COUNT(DISTINCT c.customer_id), 2) AS Avg_Spent_Per_Customer
FROM customer c
JOIN invoice i ON c.customer_id = i.customer_id
GROUP BY country
ORDER BY Customer_Count DESC;


------------------------------------------------------------------------------------------------------------
#objective 4: Calculate the total revenue and number of invoices for each country, state, and city:
------------------------------------------------------------------------------------------------------------
SELECT 
    billing_country AS Country, 
    billing_state AS State, 
    billing_city AS City, 
    SUM(total) AS Total_Revenue,
    COUNT(invoice_id) AS Number_of_Invoices
FROM invoice
GROUP BY billing_country, billing_state, billing_city
ORDER BY Total_Revenue DESC
LIMIT 10;


------------------------------------------------------------------------------------------------------------
#objective 5: Find the top 5 customers by total revenue in each country
------------------------------------------------------------------------------------------------------------

WITH CustomerSpending AS (
    SELECT 
        c.country,
        c.first_name,
        c.last_name,
        SUM(i.total) AS Total_Spent,
        DENSE_RANK() OVER (PARTITION BY c.country ORDER BY SUM(i.total) DESC) AS Customer_Rank
    FROM customer c
    JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY c.country, c.customer_id
)
SELECT 
    country,
    first_name,
    last_name,
    Total_Spent
FROM CustomerSpending
WHERE Customer_Rank <= 5
ORDER BY country ASC, Total_Spent DESC;


------------------------------------------------------------------------------------------------------------
#objective 6: Identify the top-selling track for each customer
------------------------------------------------------------------------------------------------------------
WITH TrackSalesPerCustomer AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        t.name AS Track_Name,
        SUM(il.quantity) AS Times_Purchased,
        ROW_NUMBER() OVER (PARTITION BY c.customer_id ORDER BY SUM(il.quantity) DESC, t.name ASC) AS Track_Rank
    FROM customer c
    JOIN invoice i ON c.customer_id = i.customer_id
    JOIN invoice_line il ON i.invoice_id = il.invoice_id
    JOIN track t ON il.track_id = t.track_id
    GROUP BY c.customer_id, t.track_id
)
SELECT 
    first_name, 
    last_name, 
    Track_Name, 
    Times_Purchased
FROM TrackSalesPerCustomer
WHERE Track_Rank = 1
ORDER BY last_name ASC;

------------------------------------------------------------------------------------------------------------
#objective 7: Customer Purchasing Behavior & Trends
------------------------------------------------------------------------------------------------------------

SELECT 
    c.customer_id,
    c.first_name,
    c.last_name,
    COUNT(i.invoice_id) AS Purchase_Frequency,
    ROUND(SUM(i.total), 2) AS Lifetime_Value,
    ROUND(AVG(i.total), 2) AS Average_Order_Value
FROM customer c
JOIN invoice i ON c.customer_id = i.customer_id
GROUP BY c.customer_id
ORDER BY Purchase_Frequency DESC, Lifetime_Value DESC
LIMIT 10;


------------------------------------------------------------------------------------------------------------
#objective 8: 
------------------------------------------------------------------------------------------------------------

WITH LastPurchase AS (
    SELECT MAX(invoice_date) AS Latest_Transaction FROM invoice
),
CustomerStatus AS (
    SELECT 
        c.customer_id,
        MAX(i.invoice_date) AS Individual_Last_Purchase,
        (SELECT Latest_Transaction FROM LastPurchase) AS System_Last_Date,
        DATEDIFF((SELECT Latest_Transaction FROM LastPurchase), MAX(i.invoice_date)) AS Days_Since_Last_Purchase
    FROM customer c
    JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY c.customer_id
)
SELECT 
    COUNT(CASE WHEN Days_Since_Last_Purchase > 180 THEN 1 END) AS Churned_Customers,
    COUNT(customer_id) AS Total_Customers,
    ROUND(COUNT(CASE WHEN Days_Since_Last_Purchase > 180 THEN 1 END) * 100.0 / COUNT(customer_id), 2) AS Churn_Rate_Percentage
FROM CustomerStatus;


------------------------------------------------------------------------------------------------------------
#objective 9: USA Genre Market Share & Artist Performance
------------------------------------------------------------------------------------------------------------

WITH USASales AS (
    SELECT SUM(il.unit_price * il.quantity) AS Total_USA_Revenue
    FROM invoice_line il
    JOIN invoice i ON il.invoice_id = i.invoice_id
    WHERE i.billing_country = 'USA'
)
SELECT 
    g.name AS Genre,
    ROUND(SUM(il.unit_price * il.quantity), 2) AS Genre_Sales,
    ROUND((SUM(il.unit_price * il.quantity) / (SELECT Total_USA_Revenue FROM USASales)) * 100, 2) AS Percentage_Contribution
FROM genre g
JOIN track t ON g.genre_id = t.genre_id
JOIN invoice_line il ON t.track_id = il.track_id
JOIN invoice i ON il.invoice_id = i.invoice_id
WHERE i.billing_country = 'USA'
GROUP BY g.name
ORDER BY Genre_Sales DESC;


-----------------------------------------------------------------------------------------------------------
#objective 10: Find customers who have purchased tracks from at least 3 different genres
------------------------------------------------------------------------------------------------------------

SELECT 
    c.customer_id,
    c.first_name,
    c.last_name,
    COUNT(DISTINCT t.genre_id) AS Genres_Explored,
    GROUP_CONCAT(DISTINCT g.name ORDER BY g.name SEPARATOR ', ') AS Genre_List
FROM customer c
JOIN invoice i ON c.customer_id = i.customer_id
JOIN invoice_line il ON i.invoice_id = il.invoice_id
JOIN track t ON il.track_id = t.track_id
JOIN genre g ON t.genre_id = g.genre_id
GROUP BY c.customer_id
HAVING Genres_Explored >= 3
ORDER BY Genres_Explored DESC, last_name ASC;


------------------------------------------------------------------------------------------------------------
#objective 11: Rank genres based on their sales performance in the USA
------------------------------------------------------------------------------------------------------------

SELECT 
    g.name AS Genre,
    ROUND(SUM(il.unit_price * il.quantity), 2) AS Total_Sales,
    DENSE_RANK() OVER (ORDER BY SUM(il.unit_price * il.quantity) DESC) AS Sales_Rank
FROM genre g
JOIN track t ON g.genre_id = t.genre_id
JOIN invoice_line il ON t.track_id = il.track_id
JOIN invoice i ON il.invoice_id = i.invoice_id
WHERE i.billing_country = 'USA'
GROUP BY g.name;


------------------------------------------------------------------------------------------------------------
#objective 12: Identify customers who have not made a purchase in the last 3 months
------------------------------------------------------------------------------------------------------------

WITH LatestSystemDate AS (
    SELECT MAX(invoice_date) AS Max_Date FROM invoice
)
SELECT 
    c.customer_id,
    c.first_name, 
    c.last_name, 
    c.email,
    MAX(i.invoice_date) AS Last_Purchase_Date,
    DATEDIFF((SELECT Max_Date FROM LatestSystemDate), MAX(i.invoice_date)) AS Days_Since_Last_Purchase
FROM customer c
JOIN invoice i ON c.customer_id = i.customer_id
GROUP BY c.customer_id
HAVING Days_Since_Last_Purchase > 90
ORDER BY Days_Since_Last_Purchase DESC;
-------------------------------------------------------------------------------------------------------------------------------------


-------------------------------------
#SECTION 2: SUBJECTIVE QUESTIONS
-------------------------------------


------------------------------------------------------------------------------------------------------
#Subjective 1: Strategic Advertising Recommendations (USA)
------------------------------------------------------------------------------------------------------

SELECT 
    g.name AS Genre,
    ar.name AS Artist_Name,
    SUM(il.quantity) AS Tracks_Sold
FROM genre g
JOIN track t ON g.genre_id = t.genre_id
JOIN album al ON t.album_id = al.album_id
JOIN artist ar ON al.artist_id = ar.artist_id
JOIN invoice_line il ON t.track_id = il.track_id
JOIN invoice i ON il.invoice_id = i.invoice_id
WHERE i.billing_country = 'USA' 
  AND g.name IN ('Rock', 'Alternative & Punk', 'Metal')
GROUP BY g.name, ar.artist_id
ORDER BY g.name, Tracks_Sold DESC;


------------------------------------------------------------------------------------------------------
#Subjective 2: Global Market Genre Analysis and strategy
------------------------------------------------------------------------------------------------------

-- Objective: Identify Top Genres in International Markets (Non-USA)
WITH CountryGenreSales AS (
    SELECT 
        i.billing_country AS Country,
        g.name AS Genre,
        ROUND(SUM(il.unit_price * il.quantity), 2) AS Total_Sales,
        RANK() OVER (PARTITION BY i.billing_country ORDER BY SUM(il.unit_price * il.quantity) DESC) AS Genre_Rank
    FROM genre g
    JOIN track t ON g.genre_id = t.genre_id
    JOIN invoice_line il ON t.track_id = il.track_id
    JOIN invoice i ON il.invoice_id = i.invoice_id
    WHERE i.billing_country != 'USA'
    GROUP BY i.billing_country, g.name
)
SELECT Country, Genre, Total_Sales
FROM CountryGenreSales
WHERE Genre_Rank = 1
ORDER BY Total_Sales DESC;


------------------------------------------------------------------------------------------------------
#Subjective 3: Customer Purchasing Behavior Analysis
------------------------------------------------------------------------------------------------------

-- Subjective 3: Long-term vs. New Customer Behavior
WITH Customer_Dates AS (
    SELECT 
        c.customer_id,
        MIN(i.invoice_date) AS Joined_Date,
        COUNT(i.invoice_id) AS Frequency,
        SUM(i.total) AS Total_Spent,
        AVG(i.total) AS Avg_Ticket
    FROM customer c
    JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY c.customer_id
),
Cohort_Logic AS (
    SELECT *,
        -- We split by 2011-06-01 to ensure we get two distinct groups
        CASE WHEN Joined_Date < '2011-06-01' THEN 'Long-Term (Loyal)' 
             ELSE 'New (Acquisition)' END AS Category
    FROM Customer_Dates
)
SELECT 
    Category,
    COUNT(*) AS Total_Customers,
    ROUND(AVG(Frequency), 2) AS Avg_Purchase_Count,
    ROUND(AVG(Avg_Ticket), 2) AS Avg_Order_Value,
    ROUND(AVG(Total_Spent), 2) AS Avg_Lifetime_Value
FROM Cohort_Logic
GROUP BY Category;


------------------------------------------------------------------------------------------------------
#Subjective 4: Product Affinity & Cross-Selling Analysis
------------------------------------------------------------------------------------------------------
-- Subjective 4: Product Affinity (Genre Pairs)
SELECT 
    a.name AS Genre_A, 
    b.name AS Genre_B, 
    COUNT(*) AS Times_Purchased_Together
FROM invoice_line il1
JOIN invoice_line il2 ON il1.invoice_id = il2.invoice_id AND il1.track_id < il2.track_id
JOIN track t1 ON il1.track_id = t1.track_id
JOIN genre a ON t1.genre_id = a.genre_id
JOIN track t2 ON il2.track_id = t2.track_id
JOIN genre b ON t2.genre_id = b.genre_id
WHERE a.name <> b.name
GROUP BY Genre_A, Genre_B
ORDER BY Times_Purchased_Together DESC
LIMIT 10;

------------------------------------------------------------------------------------------------------
#Subjective 5: Regional Market & Churn Analysis
------------------------------------------------------------------------------------------------------

WITH Regional_Metrics AS (
    SELECT 
        i.billing_country AS Country,
        COUNT(DISTINCT c.customer_id) AS Total_Customers,
        ROUND(SUM(i.total), 2) AS Total_Revenue,
        ROUND(AVG(i.total), 2) AS Avg_Ticket_Size,
        -- Identify Churned Customers (No purchase in last 6 months of data)
        SUM(CASE WHEN i.invoice_date < '2013-07-01' THEN 1 ELSE 0 END) AS Potential_Churn_Signals
    FROM customer c
    JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY i.billing_country
)
SELECT 
    Country, 
    Total_Customers, 
    Total_Revenue, 
    Avg_Ticket_Size,
    ROUND((Total_Revenue / Total_Customers), 2) AS Customer_Lifetime_Value
FROM Regional_Metrics
ORDER BY Total_Revenue DESC;


------------------------------------------------------------------------------------------------------
#Subjective 6: Customer Risk Profiling & Churn Prediction
------------------------------------------------------------------------------------------------------
-- Subjective 6: Customer Risk Profiling (Recency & Frequency)
WITH Customer_Stats AS (
    SELECT 
        c.customer_id,
        c.first_name, 
        c.last_name,
        c.country,
        MAX(i.invoice_date) AS Last_Purchase,
        COUNT(i.invoice_id) AS Total_Orders,
        SUM(i.total) AS Lifetime_Spend,
        -- Calculate Days since the last purchase in the dataset
        ABS(DATEDIFF('2013-12-31', MAX(i.invoice_date))) AS Days_Since_Last_Purchase
    FROM customer c
    JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY c.customer_id
)
SELECT 
    customer_id, first_name, last_name, country, Total_Orders, Days_Since_Last_Purchase,
    CASE 
        WHEN Days_Since_Last_Purchase > 200 THEN 'High Risk (Churned)'
        WHEN Days_Since_Last_Purchase BETWEEN 100 AND 200 THEN 'Medium Risk (Lapsing)'
        ELSE 'Low Risk (Active)' 
    END AS Risk_Profile
FROM Customer_Stats
ORDER BY Days_Since_Last_Purchase DESC
LIMIT 15;

------------------------------------------------------------------------------------------------------
#Subjective 7: Customer Lifetime Value (CLV) Modeling
------------------------------------------------------------------------------------------------------
-- Subjective 7: CLV Modeling & Purchase Patterns
SELECT 
    CASE 
        WHEN Total_Orders > 10 THEN 'High-Value Loyalists'
        WHEN Total_Orders BETWEEN 5 AND 10 THEN 'Steady Repeaters'
        ELSE 'One-Time/Trial Users' 
    END AS Customer_Segment,
    COUNT(*) AS Customer_Count,
    ROUND(AVG(Lifetime_Value), 2) AS Avg_CLV,
    ROUND(AVG(Total_Orders), 2) AS Avg_Frequency,
    -- Calculate how long they stayed (Tenure in days)
    ROUND(AVG(DATEDIFF(Last_Order, First_Order)), 0) AS Avg_Tenure_Days
FROM (
    SELECT 
        c.customer_id,
        MIN(i.invoice_date) AS First_Order,
        MAX(i.invoice_date) AS Last_Order,
        COUNT(i.invoice_id) AS Total_Orders,
        SUM(i.total) AS Lifetime_Value
    FROM customer c
    JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY c.customer_id
) AS Customer_Lifecycle
GROUP BY Customer_Segment
ORDER BY Avg_CLV DESC;
------------------------------------------------------------------------------------------------------
#Subjective 8: Measuring Promotional Campaign Impact
------------------------------------------------------------------------------------------------------
-- Subjective 8: Measuring Sales Impact by Month (Campaign Analysis)
SELECT 
    DATE_FORMAT(invoice_date, '%Y-%m') AS Month_Year,
    COUNT(invoice_id) AS Total_Orders,
    ROUND(SUM(total), 2) AS Monthly_Revenue,
    COUNT(DISTINCT customer_id) AS Active_Customers,
    ROUND(SUM(total) / COUNT(invoice_id), 2) AS Avg_Order_Value
FROM invoice
GROUP BY Month_Year
ORDER BY Month_Year DESC
LIMIT 12;



------------------------------------------------------------------------------------------------------
#Subjective 10: Database Schema Evolution
------------------------------------------------------------------------------------------------------
-- Subjective 10: Adding ReleaseYear to the Album Table
ALTER TABLE album
ADD COLUMN ReleaseYear INTEGER;

-- Verification Query to see the new structure
DESCRIBE album;



------------------------------------------------------------------------------------------------------
#Subjective 11: Geographical Purchasing Behavior Analysis
------------------------------------------------------------------------------------------------------
-- Subjective 11: Geographical Purchasing Behavior Analysis
SELECT 
    c.country,
    COUNT(DISTINCT c.customer_id) AS Total_Customers,
    ROUND(SUM(i.total), 2) AS Total_Revenue,
    ROUND(AVG(i.total), 2) AS Avg_Spend_Per_Invoice,
    -- Average Tracks per Customer Calculation
    ROUND(COUNT(il.track_id) / COUNT(DISTINCT c.customer_id), 2) AS Avg_Tracks_Per_Customer
FROM customer c
JOIN invoice i ON c.customer_id = i.customer_id
JOIN invoice_line il ON i.invoice_id = il.invoice_id
GROUP BY c.country
ORDER BY Total_Revenue DESC;

----------------------------------------------------------------------------------------------------------------

