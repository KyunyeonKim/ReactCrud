package com.boardback.boardback.tenant;

import org.hibernate.context.spi.CurrentTenantIdentifierResolver;

/** Hibernate가 세션을 열 때 "지금 어느 테넌트야?"라고 묻는 곳 */
public class TenantIdentifierResolver implements CurrentTenantIdentifierResolver {

    @Override
    public String resolveCurrentTenantIdentifier() {
        String schema = TenantContext.get();
        return schema != null ? schema : TenantRegistry.DEFAULT; // 요청 밖(시작 시 등)은 기본 스키마
    }

    @Override
    public boolean validateExistingCurrentSessions() {
        return true;
    }
}
