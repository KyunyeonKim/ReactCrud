package com.boardback.boardback.tenant;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class TenantRegistryTest {

    @Test
    void emptyMappingMeansSingleTenant() {
        TenantRegistry r = new TenantRegistry("", false);
        assertThat(r.isEnabled()).isFalse();
        assertThat(r.resolve("anything.com")).contains(TenantRegistry.DEFAULT);
    }

    @Test
    void resolvesHostIgnoringCaseAndPort() {
        TenantRegistry r = new TenantRegistry("a.board.com=board_a, b.board.com=board_b", false);
        assertThat(r.resolve("A.Board.com:443")).contains("board_a");
        assertThat(r.resolve("b.board.com")).contains("board_b");
    }

    @Test
    void unknownHostFallsBackOrRejects() {
        assertThat(new TenantRegistry("a.board.com=board_a", true).resolve("x.com")).contains(TenantRegistry.DEFAULT);
        assertThat(new TenantRegistry("a.board.com=board_a", false).resolve("x.com")).isEmpty();
    }

    @Test
    void schemasIncludeDefaultWithoutDuplicates() {
        TenantRegistry r = new TenantRegistry("a=board_a,b=board_b,c=board_a,localhost=default", false);
        assertThat(r.schemas()).containsExactly("default", "board_a", "board_b");
    }

    @Test
    void rejectsUnsafeSchemaNames() {
        assertThatThrownBy(() -> new TenantRegistry("a.com=board;drop", false))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
