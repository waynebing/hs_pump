// 页面状态类型
enum ViewState{
  idle,//默认闲置状态
  busy,//加载中
  empty,//无数据
  error,//加载失败
}

// 错误类型
enum ViewStateErrorType {
  defaultError,
  networkTimeOutError, //网络错误
  unauthorizedError, //为授权(一般为未登录)
  netDataError//数据请求错误
}

class ViewStateError {
  ViewStateErrorType? _errorType;
  String? message;
  String? errorMessage;

  ViewStateError(this._errorType, {this.message, this.errorMessage}) {
    _errorType ??= ViewStateErrorType.defaultError;
    message ??= errorMessage;
  }

  ViewStateErrorType get errorType => _errorType!;

  @override
  String toString() {
    return 'ViewStateError{errorType: $_errorType, message: $message, errorMessage: $errorMessage}';
  }
}