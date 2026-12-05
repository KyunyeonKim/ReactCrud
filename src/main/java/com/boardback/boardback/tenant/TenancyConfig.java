package com.boardback.boardback.tenant;

import org.hibernate.MultiTenancyStrategy;
import org.hibernate.cfg.AvailableSettings;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.orm.jpa.HibernatePropertiesCustomizer;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;

import javax.sql.DataSource;

/** 도메인별 스키마(멀티테넌트) 설정: Hibernate SCHEMA 전략 + /api 필터 */
@Configuration
public class TenancyConfig {

    @Bean
    public HibernatePropertiesCustomizer tenancyHibernateCustomizer(DataSource dataSource) {
        return props -> {
            props.put(AvailableSettings.MULTI_TENANT, MultiTenancyStrategy.SCHEMA);
            props.put(AvailableSettings.MULTI_TENANT_CONNECTION_PROVIDER,
                    new SchemaMultiTenantConnectionProvider(dataSource));
            props.put(AvailableSettings.MULTI_TENANT_IDENTIFIER_RESOLVER,
                    new TenantIdentifierResolver());
        };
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
