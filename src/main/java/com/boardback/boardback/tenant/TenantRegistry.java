package com.boardback.boardback.tenant;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * 호스트 → DB 스키마 매핑.
 *
 * 설정: app.tenancy.mapping (환경변수 TENANT_MAPPING)
 *   예) "a.board.com=board_a,b.board.com=board_b,localhost=default"
 *   - 값 "default" = JDBC URL에 적힌 기본 스키마를 그대로 사용
 *   - 비워 두면 멀티테넌트 끔 → 모든 요청이 기본 스키마 (기존 동작)
 */
@Component
public class TenantRegistry {

    /** JDBC URL의 기본 스키마를 쓴다는 표시 */
    public static final String DEFAULT = "default";

    private static final Pattern SCHEMA_NAME = Pattern.compile("^[A-Za-z0-9_]{1,64}$");

    private final Map<String, String> hostToSchema;
    private final boolean fallbackToDefault;

    public TenantRegistry(@Value("${app.tenancy.mapping:}") String mapping,
                          @Value("${app.tenancy.fallback-to-default:true}") boolean fallbackToDefault) {
        this.hostToSchema = Collections.unmodifiableMap(parse(mapping));
        this.fallbackToDefault = fallbackToDefault;
    }

    static Map<String, String> parse(String mapping) {
        Map<String, String> result = new LinkedHashMap<>();
        if (mapping == null || mapping.trim().isEmpty()) {
            return result;
        }
        for (String pair : mapping.split(",")) {
            String trimmed = pair.trim();
            if (trimmed.isEmpty()) {
                continue;
            }
            String[] kv = trimmed.split("=", 2);
            if (kv.length != 2) {
                throw new IllegalArgumentException("TENANT_MAPPING 형식 오류 (host=schema): " + trimmed);
            }
            String host = normalizeHost(kv[0]);
            String schema = kv[1].trim();
            if (!DEFAULT.equals(schema) && !SCHEMA_NAME.matcher(schema).matches()) {
                throw new IllegalArgumentException("스키마 이름은 영문·숫자·_ 만 가능: " + schema);
            }
            result.put(host, schema);
        }
        return result;
    }

    /** "A.Board.com:443" → "a.board.com" */
    static String normalizeHost(String host) {
        String h = host.trim().toLowerCase(Locale.ROOT);
        int colon = h.indexOf(':');
        return colon >= 0 ? h.substring(0, colon) : h;
    }

    public boolean isEnabled() {
        return !hostToSchema.isEmpty();
    }

    /** 호스트에 해당하는 스키마. 모르는 호스트면 fallback 설정에 따라 default 또는 empty(→ 404) */
    public Optional<String> resolve(String host) {
        if (!isEnabled()) {
            return Optional.of(DEFAULT);
        }
        if (host != null) {
            String schema = hostToSchema.get(normalizeHost(host));
            if (schema != null) {
                return Optional.of(schema);
            }
        }
        return fallbackToDefault ? Optional.of(DEFAULT) : Optional.empty();
    }

    /** Flyway가 마이그레이션할 스키마 목록 (default 포함, 중복 제거) */
    public Set<String> schemas() {
        Set<String> all = new LinkedHashSet<>();
        all.add(DEFAULT);
        all.addAll(hostToSchema.values());
        return all;
    }

    public Map<String, String> mapping() {
        return hostToSchema;
    }
}
