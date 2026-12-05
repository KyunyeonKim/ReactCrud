package com.boardback.boardback.mapper;

import com.boardback.boardback.entity.Board;
import org.apache.ibatis.annotations.Mapper;

import java.util.List;

/**
 * board 테이블 SQL 목록. 실제 SQL은 src/main/resources/mapper/BoardMapper.xml
 * 메서드 이름 = XML의 id
 */
@Mapper
public interface BoardMapper {

    List<Board> findAll();

    Board findById(Integer no);

    int insert(Board board);   // 실행 후 board.no 에 새 번호가 채워짐

    int update(Board board);

    int deleteById(Integer no);
}
