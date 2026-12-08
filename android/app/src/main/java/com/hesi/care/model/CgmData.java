package com.hesi.care.model;

import java.io.Serializable;

public class CgmData implements Serializable
{
    private Long appId;
    private int patientId;
    private int deptId;
    //血糖数据序号，index是SQLite保留关键字，在数据表中另命名为“INDEX_NUM”
    private int index;
    private double value;
    private String measureTime;
    private String startTime;
    //数据类型：1-正常测量值；2-测量值为0的计算值；3-补充数据的值；5-当前CGM血糖值；6-已添加到BGM的当前CGM血糖值
    private int dataType;
    private String cgmSN;
    private String readerSN;
    private String manufactor;
    //判断是否需要上传的数据
    private boolean needUpload = false;
}
