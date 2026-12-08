# inTreeData 接口文档

## 基本信息

| 项目 | 内容 |
| --- | --- |
| 接口名称 | 获取院内部门树 |
| 请求方式 | GET |
| 请求路径 | `/api/v1/dept/list` |
| Dev 完整地址 | `http://39.98.139.64:8090/api/v1/dept/list` |
| Controller | `com.hesicare.business.controller.SysAIDeptController` |
| 方法 | `public BaseResVo<List<Ztree>> inTreeData(HttpServletRequest request)` |
| 是否需要登录 | 方法标注 `@PassToken`，当前接口不强制校验 token |

## 功能说明

获取状态为正常的院内医院和科室数据。当前真实接口返回的是扁平数组，不是 `children` 嵌套树。

接口内部会构造 `SysDept` 查询条件：

```java
filter.setStatus(Constants.STATUS_NORMAL);
```

然后调用：

```java
deptService.selectInDeptTree(filter);
```

返回院内部门类型的数据，节点之间通过 `id` 和 `pId` 表达父子关系。

客户端使用约定：

- 手动关联医院页面进入后先请求并缓存完整列表，但不默认展示医院。
- 用户输入医院关键字后，在本地从 `level == 2` 的节点中模糊匹配医院并展示。
- 选择医院后进入科室页，科室页也不默认展示科室。
- 用户输入科室关键字后，在本地从该医院的所有后代节点中模糊匹配科室并展示。
- 接口没有医院地址字段，客户端不展示地址。
- `test`、`prod` 院内域名待补充；绑定患者仍走院外接口 `/api/ecare/v1/patient/bind`。

## 请求参数

### Header

| 参数名 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| x-auth-token | String | 是 | AES-256-GCM 加密后的 token 字符串 |
| X-Timestamp | String | 是 | 生成 `x-auth-token` 时使用的毫秒时间戳 |

### Header 生成规则

明文格式：

```text
app89dept7sK2pR5zG1x|timestamp
```

加密规则：

- 算法：AES-256-GCM。
- IV/nonce：12 字节随机数。
- 密钥：由客户端配置提供，长度为 32 字节。
- 加密输出：`iv + cipherText + authTag` 拼接后 Base64。
- `x-auth-token` 的值为加密输出字符串。
- `X-Timestamp` 的值为同一次生成的 `timestamp`。

### Query 参数

无。

## 响应参数

返回类型：

```java
BaseResVo<List<Ztree>>
```

### BaseResVo

| 字段名 | 类型 | 说明 |
| --- | --- | --- |
| status | String | 响应状态，成功时为 `Success` |
| code | String | 响应码，成功时为 `200` |
| message | String | 响应消息，成功时为 `交易成功` |
| content | Array | 扁平节点列表，元素类型为 `Ztree` |

### Ztree

| 字段名 | 类型 | 说明 |
| --- | --- | --- |
| id | Long | 节点 ID |
| pId | Long | 父节点 ID，用于还原医院和科室层级 |
| name | String | 节点名称 |
| title | String | 节点标题 |
| checked | Boolean | 是否选中 |
| ableChecked | Boolean | zTree 勾选相关字段，APP 手动选择医院/科室时不使用 |
| open | Boolean | 是否展开 |
| nocheck | Boolean | 是否禁用勾选 |
| children | Array | 当前真实接口未返回该字段，按扁平结构处理 |
| level | Integer | 层级。当前真实数据中 `level == 2` 为医院，医院后代节点为科室/子科室 |
| outComCode | String | 院外机构编码 |

## 响应示例

```json
{
  "status": "Success",
  "code": "200",
  "message": "交易成功",
  "content": [
    {
      "id": 289,
      "pId": 100,
      "name": "上海市第一人民医院",
      "title": "上海市第一人民医院",
      "checked": false,
      "ableChecked": false,
      "open": false,
      "nocheck": false,
      "level": 2
    },
    {
      "id": 291,
      "pId": 289,
      "name": "心血管科",
      "title": "心血管科",
      "checked": false,
      "ableChecked": false,
      "open": false,
      "nocheck": false,
      "level": 3
    },
    {
      "id": 467,
      "pId": 291,
      "name": "内分泌科",
      "title": "内分泌科",
      "checked": false,
      "ableChecked": false,
      "open": false,
      "nocheck": false,
      "level": 4,
      "outComCode": "238"
    }
  ]
}
```

## 调用示例

```bash
curl -X GET "http://39.98.139.64:8090/api/v1/dept/list" \
  -H "x-auth-token: token值"
```

## 实现位置

```java
@RestController
@RequestMapping("/api/v1/dept")
public class SysAIDeptController extends BaseAppController {

    @GetMapping("/list")
    @PassToken
    public BaseResVo<List<Ztree>> inTreeData(HttpServletRequest request) {
        String token = request.getHeader("x-auth-token");

        SysDept filter = new SysDept();
        filter.setStatus(Constants.STATUS_NORMAL);
        List<Ztree> ztreeList = deptService.selectInDeptTree(filter);
        return BaseResVoBuilder.createSuccess(HeathApiStatusEnum.SUCCESS, "200", ztreeList);
    }
}
```

## 备注

- 当前接口请求需要传 `x-auth-token` 和 `X-Timestamp`。
- 部门过滤逻辑在 `SysDeptServiceImpl.selectInDeptTree` 中实现。
- 真实返回以扁平列表为准，客户端应通过 `id`、`pId`、`level` 还原医院和科室关系。
- 手动绑定最终接口不是本接口；本接口只提供院内医院/科室候选项，绑定仍调用院外 `/api/ecare/v1/patient/bind`。
