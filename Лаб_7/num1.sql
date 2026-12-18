USE [Main]

-- Задание 1

-- Начало транзакции
BEGIN TRANSACTION
    -- Точка сохранения
    SAVE TRANSACTION st

    -- Добавляем данные
    INSERT INTO Sale (price, [count], [date], discount, edition_id)
    VALUES (900.00, 10, '2024-12-31', 0.00, 1)
    
    SELECT '1. Данные до отката' AS Step, * FROM Sale WHERE price = 900.00

    -- Откат к точке сохранения st
    ROLLBACK TRANSACTION st
    
    SELECT '2. Данные после отката' AS Step, * FROM Sale WHERE price = 900.00

    -- Снова добавляем данные
    INSERT INTO Sale (price, [count], [date], discount, edition_id)
    VALUES (900.00, 10, '2024-12-31', 0.00, 1)
    
    SELECT '3. Снова добавили' AS Step, * FROM Sale WHERE price = 900.00

-- Фиксируем транзакцию
COMMIT TRANSACTION

-- Данные после транзакции
SELECT * FROM Sale WHERE price = 900.00