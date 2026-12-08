
class LogFileUtil{

  ///获取文件名(带路径)
  static String getFileNameWithExtend(String fileUrl) {
    return '${getFileName(fileUrl)}.${getFileExtend(fileUrl)}';
  }

  ///获取文件名(不带路径)
  static String getFileName(String fileUrl) {
    return fileUrl.substring(
        fileUrl.lastIndexOf('/') + 1, fileUrl.lastIndexOf('.'));
  }

  ///获取文件类型
  static String getFileExtend(String fileUrl) {
    return fileUrl.substring(fileUrl.lastIndexOf('.') + 1);
  }
}