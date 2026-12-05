package com.boardback.boardback.entity;

import lombok.Getter;
import lombok.Setter;

/**
 * board 테이블 한 줄. MyBatis가 컬럼을 필드에 채워 줌
 * (member_no → memberNo : map-underscore-to-camel-case 설정)
 */
@Getter
@Setter
public class Board {

    private Integer no;
    private String type;
    private String title;
    private String contents;
    private Integer memberNo;
}
