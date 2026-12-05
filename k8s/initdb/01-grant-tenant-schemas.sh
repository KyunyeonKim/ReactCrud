#!/bin/sh
# MySQL 컨테이너 최초 생성 때 1번 실행 (docker-entrypoint-initdb.d)
# 앱 계정이 board_ 로 시작하는 테넌트 스키마를 만들고 쓸 수 있게 권한 부여
mysql --protocol=socket -uroot -p"${MYSQL_ROOT_PASSWORD}" <<SQL
GRANT ALL PRIVILEGES ON \`board\\_%\`.* TO '${MYSQL_USER}'@'%';
FLUSH PRIVILEGES;
SQL
