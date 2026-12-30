# SQL

참고: 예시의 테이블은 영화 대여점의 샘플 데이터인 [Sakila](https://dev.mysql.com/doc/sakila/en/)에서 가져왔다. 테이블 구성은 [W1M3](../missions/w1m3.md)에 있다.

## 핵심 개념

### 그레인

- 그레인은 테이블의 한 행이 무엇을 뜻하는지다.
- 예: `film`의 한 행은 영화 한 편이고, `inventory`의 한 행은 매장이 가진 그 영화의 재고 하나다.
- `GROUP BY`나 `JOIN`을 쓰면 결과의 그레인이 바뀐다.

### 1:N 관계의 JOIN

- 고객 2명과 대여 4건을 JOIN하면 결과는 4행이다. 한 행의 뜻이 고객 한 명에서 대여 한 건으로 바뀐다.
- 그대로 고객 수를 세면 틀린다. `COUNT(*)`는 4이고 `COUNT(DISTINCT 고객)`은 2다.
- `JOIN`은 짝이 없는 행을 뺀다. 대여가 없는 고객도 남기려면 `LEFT JOIN`을 쓴다.
- 두 테이블의 행 수가 같아도 1:1이라는 뜻은 아니다. 한쪽을 기준으로 상대가 몇 건인지 세어 확인한다.

### 집계 함수와 `GROUP BY`

- 집계 함수는 여러 행을 모아 값 하나로 계산한다. `COUNT()`는 개수를 세고, `SUM()`은 값을 더한다.
- `GROUP BY`는 어떻게 묶을지 정하고, 집계 함수는 묶음마다 무엇을 계산할지 정한다.
- `GROUP BY` 없이 집계 함수를 쓰면 전체를 한 묶음으로 본다.

예시의 `film`은 한 행이 영화 한 편인 테이블이고, `rating`은 영화의 관람 등급이다.

| 쿼리 | 묶음 | 결과 |
|---|---|---|
| `SELECT COUNT(*) FROM film` | 전체가 한 묶음 | 한 행: 1000 |
| `SELECT rating, COUNT(*) FROM film GROUP BY rating` | 등급마다 한 묶음 | 5행: 등급별 영화 수 |

`GROUP BY`를 쓰면 `SELECT`에는 두 가지만 넣을 수 있다.

1. `GROUP BY`에 쓴 컬럼
2. 집계 함수

- 등급으로 묶고 `title`을 넣으면 오류가 난다. 한 묶음에 제목이 여러 개라 하나를 정할 수 없기 때문이다.
- 예외: 묶은 컬럼이 정해지면 값도 하나로 정해지는 컬럼은 MySQL이 허용한다. 예: `customer_id`로 묶을 때의 고객 이름
- 문제에 "~별"이 있으면 `GROUP BY`를 쓴다. 예: 카테고리별 매출

### 서브쿼리

- `WHERE`는 행을 하나씩 거르는 단계라 `AVG()` 같은 집계 함수를 바로 쓸 수 없다.
- 평균을 서브쿼리로 먼저 구한 뒤 비교한다.

```sql
SELECT title, rental_rate
FROM film
WHERE rental_rate > (SELECT AVG(rental_rate) FROM film);
```

### `UNION ALL`

- 여러 `SELECT`의 결과를 위아래로 이어 붙인다. `JOIN`은 옆으로 붙는다.
- `UNION`은 중복된 행을 제거하고, `UNION ALL`은 모두 남긴다.

### NULL

- `= NULL`로는 찾을 수 없고 `IS NULL`을 쓴다.
- `SUM(컬럼 IS NULL)`로 NULL의 개수를 센다. MySQL에서는 조건이 참이면 1, 거짓이면 0이기 때문이다.
- NULL의 뜻은 컬럼마다 다르다. 예: `rental.return_date`가 NULL이면 아직 반납하지 않은 대여다.

### 트랜잭션

- 여러 SQL을 전부 저장하거나 전부 취소하는 단위다.
- `autocommit`이 켜져 있으면 SQL마다 바로 저장되어 `rollback`으로 취소되지 않는다.

### SQL Injection

- 입력값을 SQL 문자열에 이어 붙이면 입력값이 SQL의 일부로 실행된다.
- 값은 파라미터 바인딩(`%s`)으로 넘긴다.
- 컬럼 이름은 바인딩할 수 없다. 허용한 이름의 목록에 있는지 확인한다.

## 참고 자료

- [Sakila Sample Database](https://dev.mysql.com/doc/sakila/en/)

## 관련 노트

- [위키 목차](../README.md)
- [W1M2](../missions/w1m2.md)
- [W1M3](../missions/w1m3.md)
- [데이터 모델링](data-modeling.md)
- [2026-12-29 회고](../retrospective/2026-12-29.md)
