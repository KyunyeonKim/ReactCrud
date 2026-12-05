package com.boardback.boardback.service;

import com.boardback.boardback.Exception.ResourceNotFoundException;
import com.boardback.boardback.entity.Board;
import com.boardback.boardback.mapper.BoardMapper;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

@Service
public class BoardService {

    private final BoardMapper boardMapper;

    public BoardService(BoardMapper boardMapper) {
        this.boardMapper = boardMapper;
    }

    public List<Board> getAllBoard() {
        return boardMapper.findAll();
    }

    @Transactional
    public Board createBoard(Board board) {
        board.setNo(null);
        boardMapper.insert(board);          // board.no 에 새 번호가 들어옴
        return boardMapper.findById(board.getNo());
    }

    public ResponseEntity<Board> getBoard(Integer no) {
        return ResponseEntity.ok(findOrThrow(no));
    }

    @Transactional
    public ResponseEntity<Board> updateBoard(Integer no, Board updatedBoard) {
        Board board = findOrThrow(no);
        board.setType(updatedBoard.getType());
        board.setTitle(updatedBoard.getTitle());
        board.setContents(updatedBoard.getContents());
        boardMapper.update(board);
        return ResponseEntity.ok(boardMapper.findById(no));
    }

    @Transactional
    public ResponseEntity<Map<String, Boolean>> deleteBoard(Integer no) {
        findOrThrow(no);
        boardMapper.deleteById(no);
        Map<String, Boolean> response = new HashMap<>();
        response.put("Delete Board Data by id :[" + no + "]", Boolean.TRUE);
        return ResponseEntity.ok(response);
    }

    private Board findOrThrow(Integer no) {
        Board board = boardMapper.findById(no);
        if (board == null) {
            throw new ResourceNotFoundException("Not exist Board Data by no : [" + no + "]");
        }
        return board;
    }
}
