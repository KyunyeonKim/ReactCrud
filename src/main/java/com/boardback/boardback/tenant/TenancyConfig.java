package com.boardback.boardback.tenant;

import com.zaxxer.hikari.HikariDataSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.jdbc.DataSourceProperties;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.core.Ordered;

import javax.sql.DataSource;

/**
 * 도메인별 스키마(멀티테넌트) 설정
 *  1) HikariCP 커넥션 풀 (spring.datasource.* 설정 그대로 사용)
 *  2) 그 풀을 TenantAwareDataSource로 감싸서 MyBatis·Flyway·헬스체크가 쓰게 함 (@Primary)
 *  3) /api/* 요청마다 Host → 스키마를 정하는 TenantFilter
 */
@Configuration
public class TenancyConfig {

    @Bean
    @ConfigurationProperties("spring.datasource.hikari")
    public HikariDataSource hikariDataSource(DataSourceProperties properties) {
        return properties.initializeDataSourceBuilder().type(HikariDataSource.class).build();
    }

    @Bean
    @Primary
    public DataSource dataSource(HikariDataSource hikariDataSource) {
        return new TenantAwareDataSource(hikariDataSource);
    }

    @Bean
    public FilterRegistrationBean<TenantFilter> tenantFilter(
            TenantRegistry registry,
            @Value("${app.tenancy.trust-forwarded-host:false}") boolean trustForwardedHost) {
        FilterRegistrationBean<TenantFilter> bean =
                new FilterRegistrationBean<>(new TenantFilter(registry, trustForwardedHost));
        bean.addUrlPatterns("/api/*");               // /actuator 헬스체크는 테넌트와 무관
        bean.setOrder(Ordered.HIGHEST_PRECEDENCE + 10);
        return bean;
    }
}
