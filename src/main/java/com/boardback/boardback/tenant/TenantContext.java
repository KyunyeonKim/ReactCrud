package com.boardback.boardback.tenant;

/**
 * 지금 처리 중인 요청의 테넌트(=DB 스키마)를 스레드에 보관.
 * TenantFilter가 요청 시작 때 넣고, 끝나면 반드시 지운다.
 */
public final class TenantContext {

    private static final ThreadLocal<String> CURRENT = new ThreadLocal<>();

    private TenantContext() {
    }

    public static void set(String schema) {
        CURRENT.set(schema);
    }

    public static String get() {
        return CURRENT.get();
    }

    public static void clear() {
        CURRENT.remove();
    }
}
