package com.boardback.boardback.tenant;

import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.configuration.FluentConfiguration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.InitializingBean;
import org.springframework.stereotype.Component;

import javax.sql.DataSource;

/**
 * 앱이 켜질 때 테넌트 스키마마다 Flyway 마이그레이션 (스키마가 없으면 생성).
 * 같은 db/migration SQL을 스키마별로 적용 → 모든 테넌트가 같은 테이블 구조.
 * 여러 Pod가 동시에 떠도 Flyway가 DB 잠금으로 한 번만 적용.
 */
@Component
public class TenantFlywayMigrator implements InitializingBean {

    private static final Logger log = LoggerFactory.getLogger(TenantFlywayMigrator.class);

    private final DataSource dataSource;
    private final TenantRegistry registry;

    public TenantFlywayMigrator(DataSource dataSource, TenantRegistry registry) {
        this.dataSource = dataSource;
        this.registry = registry;
    }

    @Override
    public void afterPropertiesSet() {
        for (String schema : registry.schemas()) {
            FluentConfiguration config = Flyway.configure()
                    .dataSource(dataSource)
                    .locations("classpath:db/migration")
                    .baselineOnMigrate(true)
                    .baselineVersion("0");
            if (!TenantRegistry.DEFAULT.equals(schema)) {
                config.schemas(schema); // MySQL: 없으면 CREATE DATABASE 후 그 안에 테이블 생성
            }
            int applied = config.load().migrate().migrationsExecuted;
            log.info("Flyway tenant schema={} migrations applied={}", schema, applied);
        }
        log.info("Tenancy {} mapping={}", registry.isEnabled() ? "ON" : "OFF", registry.mapping());
    }
}
