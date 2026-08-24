--PRAGMA TABLE_INFO(customers);
--PRAGMA TABLE_INFO(shap_values);

--DROP TABLE IF EXISTS customers;

-- i want show the first 10 rows of the customers table

---SELECT * FROM customers LIMIT 10;

---SELECT * FROM customers WHERE id in (10, 13, 14);
--SELECT * FROM customers;
--SELECT * FROM shap_values LIMIT 10;

--DELETE FROM shap_values;
--UPDATE customers SET has_shap = 0 WHERE has_shap = 1;
--SELECT COUNT(*) FROM customers WHERE has_shap = 0;