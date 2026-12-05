package com.boardback.boardback.tenant;

import org.springframework.http.HttpStatus;
import org.springframework.web.filter.OncePerRequestFilter;

import javax.servlet.FilterChain;
import javax.servlet.ServletException;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.Optional;

/**
 * /api/* 요청의 호스트를 보고 테넌트(스키마)를 정한다.
 *
 * - 운영: CloudFront가 사용자가 접속한 도메인을 Host 헤더로 그대로 전달 (AllViewer 정책)
 * - 로컬: npm start 개발 서버 프록시가 원래 호스트를 X-Forwarded-Host 로 보냄
 *   → app.tenancy.trust-forwarded-host=true 일 때만 이 헤더를 믿는다
 *     (운영에서 켜면 사용자가 헤더를 조작해 다른 테넌트로 갈 수 있으니 끔)
 */
public class TenantFilter extends OncePerRequestFilter {

    private final TenantRegistry registry;
    private final boolean trustForwardedHost;

    public TenantFilter(TenantRegistry registry, boolean trustForwardedHost) {
        this.registry = registry;
        this.trustForwardedHost = trustForwardedHost;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain chain) throws ServletException, IOException {
        String host = request.getHeader("Host");
        if (trustForwardedHost) {
            String forwarded = request.getHeader("X-Forwarded-Host");
            if (forwarded != null && !forwarded.trim().isEmpty()) {
                host = forwarded.split(",")[0];
            }
        }

        Optional<String> schema = registry.resolve(host);
        if (!schema.isPresent()) {
            response.sendError(HttpStatus.NOT_FOUND.value(), "Unknown tenant host");
            return;
        }

        TenantContext.set(schema.get());
        try {
            chain.doFilter(request, response);
        } finally {
            TenantContext.clear();
        }
    }
}
