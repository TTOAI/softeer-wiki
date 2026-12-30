# W1M2: 가상 리눅스에 MySQL 설치

## 1. VM 환경

- 호스트: macOS (Apple Silicon)
- 가상화 도구: UTM (QEMU 방식)
- 게스트 OS: Ubuntu Server 26.04.1 LTS (ARM64)
- VM 사양: vCPU 2, 메모리 4GB, 디스크 20GB

| 항목 | 명령 | 결과 |
|---|---|---|
| OS 버전 | `cat /etc/os-release` | Ubuntu 26.04.1 LTS (Resolute Raccoon) |
| CPU | `nproc` | 2 |
| 메모리 | `free -h` | 전체 3.3Gi, 사용 가능 2.9Gi |
| 디스크 | `df -h` | `/` 9.8G 중 3.8G 사용 (41%) |
| IP 주소 | `ip addr` | `10.0.2.15/24` (`enp0s1`) |

디스크 20GB 중 `/`에는 10GB가 할당되어 있다.
나머지는 `/boot`, `/boot/efi`와 LVM의 여유 공간이다.

## 2. 네트워크 구성

NAT와 포트포워딩을 사용한다.
UTM에서는 네트워크 모드를 Emulated VLAN으로 설정해야 포트포워딩을 쓸 수 있다.

| 용도 | 호스트 | VM |
|---|---|---|
| SSH | `127.0.0.1:2222` | `22` |
| MySQL | `127.0.0.1:13306` | `3306` |

호스트의 3306 포트는 이미 설치된 MySQL이 사용하고 있어 13306 포트를 사용한다.

고른 이유: NAT를 쓰면 같은 네트워크의 다른 기기가 VM에 직접 접속할 수 없다.
필요한 포트만 호스트의 `127.0.0.1`에 열 수 있고, 네트워크가 바뀌어도 접속 주소가 그대로다.

## 3. 설치와 설정

MySQL 버전(`mysql --version`): 8.4.13 (`8.4.13-0ubuntu0.26.04.1`, aarch64)

### SSH 접속 (호스트)

```bash
ssh -p 2222 <VM 사용자>@127.0.0.1
```

### MySQL 설치 (VM)

```bash
sudo apt update
sudo apt install -y mysql-server
mysql --version
systemctl status mysql --no-pager
sudo mysql_secure_installation
```

`mysql_secure_installation`에서 선택한 설정은 다음과 같다.

- 비밀번호 검사(VALIDATE PASSWORD): 사용, MEDIUM
- 익명 사용자: 삭제
- root 원격 접속: 차단
- `test` 데이터베이스: 삭제
- root 비밀번호: 설정하지 않음. Ubuntu에서는 `auth_socket`으로 인증한다.

### 데이터베이스와 사용자 생성 (VM)

`sudo mysql`로 접속해 실행한다.
Emulated VLAN에서는 호스트의 접속이 VM에 `10.0.2.x` 주소로 보이므로 이 대역에서만 접속을 허용한다.

```sql
CREATE DATABASE softeer CHARACTER SET utf8mb4;
CREATE USER 'softeer_user'@'10.0.2.%' IDENTIFIED BY '<비밀번호>';
GRANT ALL PRIVILEGES ON softeer.* TO 'softeer_user'@'10.0.2.%';

-- 권한과 root 접속 위치 확인. root의 host는 localhost만 있어야 한다.
SHOW GRANTS FOR 'softeer_user'@'10.0.2.%';
SELECT user, host, plugin FROM mysql.user;
```

### 외부 접속 허용 (VM)

`/etc/mysql/mysql.conf.d/mysqld.cnf`에서 `bind-address`를 바꾼다.

```ini
bind-address = 0.0.0.0
```

```bash
sudo systemctl restart mysql
sudo ss -tlnp | grep 3306
```

### 접속 확인 (호스트)

`@@hostname`이 VM의 이름이면 VM의 MySQL에 접속한 것이다.

```bash
mysql -h 127.0.0.1 -P 13306 -u softeer_user -p softeer -e "SELECT @@hostname, VERSION(), CURRENT_USER()"
```

```text
+----------------+-------------------------+-----------------------+
| @@hostname     | VERSION()               | CURRENT_USER()        |
+----------------+-------------------------+-----------------------+
| softeer-ubuntu | 8.4.13-0ubuntu0.26.04.1 | softeer_user@10.0.2.% |
+----------------+-------------------------+-----------------------+
```

### 재부팅 후 자동 시작 확인 (VM)

재부팅한 뒤 MySQL을 직접 시작하지 않고 상태를 확인했다.

```bash
sudo reboot
systemctl status mysql --no-pager
systemctl show mysql -p ActiveEnterTimestampMonotonic
```

```text
     Loaded: loaded (/usr/lib/systemd/system/mysql.service; enabled; preset: enabled)
     Active: active (running)
ActiveEnterTimestampMonotonic=4410030
```

`ActiveEnterTimestampMonotonic`은 부팅한 때부터 잰 시간이며 단위는 마이크로초다.
MySQL은 부팅하고 약 4.4초 뒤에 자동으로 시작됐다.

### 백업과 복원 (VM)

`softeer` DB를 `mysqldump`로 백업하고 새 DB인 `softeer_restore`에 복원했다.

```bash
sudo mysqldump --single-transaction softeer > softeer_backup.sql
sudo mysql -e "CREATE DATABASE softeer_restore CHARACTER SET utf8mb4"
sudo mysql softeer_restore < softeer_backup.sql
sudo mysql -t -e "CHECKSUM TABLE softeer.member, softeer_restore.member, softeer.orders, softeer_restore.orders"
```

```text
+------------------------+------------+
| Table                  | Checksum   |
+------------------------+------------+
| softeer.member         |  372375486 |
| softeer_restore.member |  372375486 |
| softeer.orders         | 3346329977 |
| softeer_restore.orders | 3346329977 |
+------------------------+------------+
```

두 DB의 체크섬이 테이블마다 같으므로 데이터가 그대로 복원됐다.

## 4. 노트북 실행 (호스트)

`.env.example`을 `.env`로 복사하고 비밀번호를 채운 뒤 `W1M2.ipynb`를 실행한다.

```bash
cp .env.example .env
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

## 5. 겪었던 문제와 해결 방법

| 문제 | 원인 | 해결 |
|---|---|---|
| 설치 후 재부팅하니 설치 화면이 다시 나옴 | 설치용 ISO가 VM에 연결되어 있어 ISO로 부팅됨 | VM을 끄고 UTM의 CD/DVD에서 ISO를 꺼낸 뒤 다시 켬 |
| `ERROR 2003 (HY000): Can't connect to MySQL server on '127.0.0.1:13306' (111)` | 호스트에서 실행할 명령을 VM 안에서 실행함. 13306은 호스트에만 있는 포트라 VM에서는 접속이 거부됨 | 호스트의 터미널에서 같은 명령을 실행함 |
| VS Code의 커널 목록에 `w1m2/.venv`가 나오지 않음 | Python Environments 확장은 기본값으로 연 폴더와 한 단계 아래의 `.venv`만 찾음. `softeer-missions/w1m2/.venv`는 두 단계 아래에 있음 | `.vscode/settings.json`의 `python-envs.workspaceSearchPaths`에 `softeer-missions/*/.venv`를 추가함 |
| 재부팅 후 `systemctl status`의 MySQL 시작 시각이 VM의 부팅 시각보다 1시간 24분 빠름 | VM의 시계가 늦은 상태로 부팅됐고, MySQL이 시작된 뒤 `chronyd`가 시계를 5070초 앞으로 맞춤. 시계가 늦어진 것은 호스트가 잠자기에 들어가 VM이 멈췄기 때문으로 추정함 | 시계와 상관없는 `ActiveEnterTimestampMonotonic`으로 시작 시점을 확인함 |
