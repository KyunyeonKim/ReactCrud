package com.boardback.boardback.tenant;

import org.springframework.jdbc.datasource.DelegatingDataSource;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.SQLException;

/**
 * 커넥션 풀(HikariCP)은 하나, 커넥션을 꺼낼 때 요청의 테넌트 스키마로 전환.
 * MySQL에서 스키마 = 데이터베이스 = JDBC catalog 이라 setCatalog 한 줄이면 됨.
 * MyBatis SQL에는 스키마를 안 붙이므로 → 전환된 스키마의 board 테이블을 읽음.
 * 반납할 때 HikariCP가 catalog를 원래 값(boarddb)으로 되돌림.
 */
public class TenantAwareDataSource extends DelegatingDataSource {

    public TenantAwareDataSource(DataSource target) {
        super(target);
    }

    @Override
    public Connection getConnection() throws SQLException {
        return switchSchema(super.getConnection());
    }

    @Override
    public Connection getConnection(String username, String password) throws SQLException {
        return switchSchema(super.getConnection(username, password));
    }

    private Connection switchSchema(Connection connection) throws SQLException {
        String schema = TenantContext.get();   // TenantFilter가 요청마다 넣음, 요청 밖이면 null
        if (schema != null && !TenantRegistry.DEFAULT.equals(schema)) {
            try {
                connection.setCatalog(schema);   // TenantRegistry에서 이름 검증 완료
            } catch (SQLException e) {
                connection.close();
                throw e;
            }
        }
        return connection;
    }
}
