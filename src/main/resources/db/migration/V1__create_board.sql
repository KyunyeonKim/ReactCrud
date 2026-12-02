-- V1: board 테이블 (기존 JPA ddl-auto 가 만들던 구조와 동일)
-- IF NOT EXISTS: 이미 테이블이 있는 기존 DB에서도 안전하게 실행됩니다 (baseline 0 → V1).
CREATE TABLE IF NOT EXISTS board (
    no        INT          NOT NULL AUTO_INCREMENT,
    type      VARCHAR(255) NULL,
    title     VARCHAR(255) NULL,
    contents  VARCHAR(255) NULL,
    member_no INT          NULL,
    PRIMARY KEY (no)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;
