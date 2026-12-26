# 商品查询性能优化（MySQL 索引实战）

在 300 万行商品表上，把「品牌 + 价格区间」查询从全表扫描优化到索引范围扫描，
并解决深分页越翻越慢的问题。

## 环境
- MySQL 8.0
- Python + mysql-connector-python

## 优化前后

| 场景 | 优化前 | 优化后 |
|---|---|---|
| 品牌 + 价格区间查询 | 全表扫描 type=ALL | 联合索引 (brand_name, price)，type=range |
| 深分页 limit 2000000,10 | 2.28 秒 | where id > ? limit 10，0.01 秒（228 倍） |

## 实测（预热 1 次 + 20 次取平均）

对 `name` 字段的等值查询（`where name = '商品000000'`）：

- 无索引：4204 ms
- 建 `name` 单列索引后：0.37 ms
- 提升 11412 倍

## 联合索引与最左前缀

另针对「品牌 + 价格区间」查询，建 `(brand_name, price)` 联合索引，
`explain` 的 `type` 由 `ALL` 降为 `range`，扫描行数从 290 万降到估算 145 万。

列顺序按最左前缀原则：等值列 `brand_name` 在前，范围列 `price` 在后。


## 索引失效的 5 种情况
1. 左模糊 `like '%xx'`
2. 隐式类型转换（varchar 列传数字）
3. 索引列上做运算 `where id + 1 = 100`
4. 索引列上套函数 `where upper(name) = 'A'`
5. 联合索引跳过最左列

## 文件
`benchmark.py` — 计时脚本，两种查询各跑 20 次取平均
