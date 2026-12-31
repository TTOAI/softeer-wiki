-- W1M3: SQL로 비즈니스 데이터를 탐색하고 검증하기
-- 실행: mysql -h 127.0.0.1 -P 13306 -u softeer_user -p sakila < mission.sql

USE sakila;


-- ============================================================
-- 데이터 확인
-- ============================================================

-- 테이블 8개의 행 수
SELECT 'customer' AS table_name, COUNT(*) AS row_count FROM customer
UNION ALL
SELECT 'rental', COUNT(*) FROM rental
UNION ALL
SELECT 'payment', COUNT(*) FROM payment
UNION ALL
SELECT 'inventory', COUNT(*) FROM inventory
UNION ALL
SELECT 'film', COUNT(*) FROM film
UNION ALL
SELECT 'film_category', COUNT(*) FROM film_category
UNION ALL
SELECT 'category', COUNT(*) FROM category
UNION ALL
SELECT 'store', COUNT(*) FROM store;


-- 연결 컬럼과 날짜 컬럼의 NULL 개수
-- NULL을 넣을 수 있는 컬럼만 information_schema.columns에서 골라 확인
SELECT 'customer.last_update' AS column_name, COUNT(*) AS total_rows, SUM(last_update IS NULL) AS null_count FROM customer
UNION ALL
SELECT 'film.release_year', COUNT(*), SUM(release_year IS NULL) FROM film
UNION ALL
SELECT 'film.original_language_id', COUNT(*), SUM(original_language_id IS NULL) FROM film
UNION ALL
SELECT 'payment.rental_id', COUNT(*), SUM(rental_id IS NULL) FROM payment
UNION ALL
SELECT 'payment.last_update', COUNT(*), SUM(last_update IS NULL) FROM payment
UNION ALL
SELECT 'rental.return_date', COUNT(*), SUM(return_date IS NULL) FROM rental;


-- ============================================================
-- STEP 0. 진단 문제
-- ============================================================

-- 0-1. 활성 고객을 성, 이름 순으로 정렬
SELECT customer_id, last_name, first_name
FROM customer
WHERE active = 1
ORDER BY last_name, first_name;


-- 0-2. 대여료가 4 이상인 영화의 제목과 등급
SELECT title, rating
FROM film
WHERE rental_rate >= 4;


-- 0-3. 등급별 영화 수와 평균 대여료
SELECT rating, COUNT(*) AS film_count, ROUND(AVG(rental_rate), 2) AS avg_rental_rate
FROM film
GROUP BY rating;


-- 0-4. 고객 이름, 이메일, 소속 매장 번호
SELECT c.first_name, c.last_name, c.email, s.store_id
FROM customer c
JOIN store s ON s.store_id = c.store_id;


-- 0-5. 평균 대여료보다 대여료가 높은 영화
SELECT title, rental_rate
FROM film
WHERE rental_rate > (SELECT AVG(rental_rate) FROM film);


-- ============================================================
-- STEP 1. 다중 JOIN과 집계
-- ============================================================

-- 1-1. 카테고리별 대여 건수와 총 매출
-- 비즈니스 질문: 어떤 카테고리의 영화를 더 들여와야 하는가?
-- 사용한 테이블: category, film_category, inventory, rental, payment
SELECT c.name AS category,
       COUNT(r.rental_id) AS rental_count,
       SUM(p.amount) AS total_sales
FROM category c
JOIN film_category fc ON fc.category_id = c.category_id
JOIN inventory i ON i.film_id = fc.film_id
JOIN rental r ON r.inventory_id = i.inventory_id
JOIN payment p ON p.rental_id = r.rental_id
GROUP BY c.category_id, c.name
ORDER BY total_sales DESC;


-- 1-2. 한 번도 대여하지 않은 고객
-- 비즈니스 질문: 가입만 하고 대여하지 않아 첫 대여 쿠폰을 보낼 고객은 누구인가?
-- 사용한 테이블: customer, rental
SELECT c.customer_id, c.first_name, c.last_name, c.email
FROM customer c
LEFT JOIN rental r ON r.customer_id = c.customer_id
WHERE r.rental_id IS NULL;


-- 1-3. 대여 횟수가 30회 이상인 고객의 대여 횟수와 총 결제액
-- 비즈니스 질문: 자주 빌려서 단골 혜택을 줄 고객은 누구인가?
-- 사용한 테이블: customer, rental, payment
SELECT c.customer_id, c.first_name, c.last_name,
       COUNT(r.rental_id) AS rental_count,
       SUM(p.amount) AS total_payment
FROM customer c
JOIN rental r ON r.customer_id = c.customer_id
JOIN payment p ON p.rental_id = r.rental_id
GROUP BY c.customer_id, c.first_name, c.last_name
HAVING COUNT(r.rental_id) >= 30
ORDER BY rental_count DESC, total_payment DESC;


-- 1-4. 매장별 활성 고객 수, 전체 대여 건수, 총 매출
-- 비즈니스 질문: 매장마다 이용 고객, 대여, 매출은 얼마나 되는가?
-- 사용한 테이블: store, inventory, rental, customer, payment
-- 매장 기준: 대여한 재고가 있는 매장
-- customer_count: 이 매장의 재고를 빌린 적 있는 활성 고객 수
-- count_without_distinct: DISTINCT 없이 셌을 때와 비교하는 컬럼
SELECT s.store_id,
       COUNT(DISTINCT CASE WHEN c.active = 1 THEN c.customer_id END) AS customer_count,
       COUNT(CASE WHEN c.active = 1 THEN c.customer_id END) AS count_without_distinct,
       COUNT(r.rental_id) AS rental_count,
       SUM(p.amount) AS total_sales
FROM store s
JOIN inventory i ON i.store_id = s.store_id
JOIN rental r ON r.inventory_id = i.inventory_id
JOIN customer c ON c.customer_id = r.customer_id
JOIN payment p ON p.rental_id = r.rental_id
GROUP BY s.store_id;
