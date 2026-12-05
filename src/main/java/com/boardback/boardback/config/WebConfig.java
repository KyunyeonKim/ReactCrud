package com.boardback.boardback.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.CorsRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * CORS 설정.
 * - 로컬: npm start 개발 서버(http://localhost:3000, 테넌트는 http://a.localhost:3000 등)가 /api 를 프록시로 넘김
 * - AWS: CloudFront(https://*.cloudfront.net)가 /api/* 를 ALB Gateway로 넘김
 * 허용 주소는 app.cors.allowed-origins (환경변수 CORS_ALLOWED_ORIGINS) 로 바꿀 수 있음.
 */
@Configuration
public class WebConfig implements WebMvcConfigurer {

    @Value("${app.cors.allowed-origins}")
    private String[] allowedOrigins;

    @Override
    public void addCorsMappings(CorsRegistry registry) {
        registry.addMapping("/api/**")
                .allowedOriginPatterns(allowedOrigins)
                .allowedMethods("GET", "POST", "PUT", "DELETE", "OPTIONS");
    }
}
