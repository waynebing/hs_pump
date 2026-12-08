package com.hesi.care.utils;

import android.text.TextUtils;

import java.text.DateFormat;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

public class DateUtils {
    private static final String TAG = "DateUtils";
    public static final String TIME_FORMAT_DEFAULT = "yyyy-MM-dd HH:mm:ss";
    public static final String Y_M_D_HMS = "yyyy-MM-dd HH:mm:ss";

    /**
     * 时间格式转换
     *
     * @param dateSource 源时间
     * @param destFormat 目标时间格式
     */
    public static String toTargetFormat(long dateSource, String destFormat) {
        Date time = new Date(dateSource);
        SimpleDateFormat formatter = new SimpleDateFormat(destFormat, Locale.CHINA);
        return formatter.format(time);
    }

    /**
     * 将日期格式准换为制定字符串形势
     *
     * @param date       被转换的时间
     * @param destFormat 被转换的格式
     * @return 转换后的时间
     */
    public static String convertDate(Date date, String destFormat) {
        String dateString = "";
        if (date != null && !TextUtils.isEmpty(destFormat)) {
            DateFormat dateFormat = new SimpleDateFormat(destFormat, Locale.CHINA);
            dateString = dateFormat.format(date);
        }
        return dateString;
    }

    /**
     * 将毫秒值转换为指定格式的string
     *
     * @param dateMill   被转换的时间（毫秒）
     * @param destFormat 被转换的格式
     * @return 转换后的时间
     */
    public static String convertDate(long dateMill, String destFormat) {
        SimpleDateFormat dateFormat = new SimpleDateFormat(destFormat, Locale.CHINA);
        return dateFormat.format(dateMill);
    }
}
