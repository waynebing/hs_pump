///请求响应类
class ResultBean{
  String? status;
  String? code;
  String? message;
  var content;


  ResultBean(this.status,this.code, this.message,{this.content});

  @override
  String toString() {
    return 'ResultBean{status: $status, code: $code, message: $message,code: $code}';
  }

  bool isSuccess(){
    return status != null && ((status ?? '').isNotEmpty) && 'Success' == status;
  }
}